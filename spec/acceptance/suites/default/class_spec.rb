require 'spec_helper_acceptance'

test_name 'apache class'

describe 'apache class' do
  hosts.each do |host|
    context 'basic parameters' do
      let(:manifest) { "include 'simp_apache'" }
      let(:host_fqdn) { fact_on(host, 'networking.fqdn') }
      let(:hieradata) do
        {
          'simp_apache::rsync_web_root' => false,
          'simp_options::pki'           => true,
          'simp_options::pki::source'   => '/etc/pki/simp-testing/pki/',
        }
      end

      it 'works with no errors' do
        set_hieradata_on(host, hieradata)
        apply_manifest_on(host, manifest, catch_failures: true)
      end

      it 'reports the installed httpd version in the apache_version fact' do
        expect(on(host, 'getenforce').stdout.strip).to eq('Enforcing')

        installed = on(host, "rpm -q --qf '%{VERSION}' httpd").stdout.strip
        expect(pfact_on(host, 'apache_version')).to eq(installed)
      end

      it 'is idempotent' do
        puppet_version = pfact_on(host, 'puppetversion')
        if Gem::Version.new(puppet_version) < Gem::Version.new('6.23.0')
          # Additional run to work around PUP-7559
          apply_manifest_on(host, manifest, catch_failures: true)
        end

        apply_manifest_on(host, manifest, catch_changes: true)
      end

      it 'responds to http' do
        result = on(host, 'curl localhost')
        expect(result.output).to include("You don't have permission to access ")
      end

      context 'over TLS' do
        let(:pki) { '/etc/pki/simp-testing/pki' }
        let(:client_auth) do
          "-CAfile #{pki}/cacerts/cacerts.pem -cert #{pki}/public/#{host_fqdn}.pub -key #{pki}/private/#{host_fqdn}.pem"
        end
        let(:s_client) { "echo | openssl s_client -connect localhost:443 #{client_auth}" }

        # 'New, <protocol>, Cipher is' is printed by OpenSSL 1.1.1 (EL8) and 3.x alike
        def negotiated(result, protocol)
          expect(result.output).to match(%r{^New, #{Regexp.escape(protocol)}, Cipher is })
        end

        # A refused handshake prints an alert. 'Connection refused' (httpd not
        # running) does not match.
        def refused(result, alert)
          expect(result.output).to match(%r{alert #{alert}})
          expect(result.output).to match(%r{^New, \(NONE\), Cipher is \(NONE\)})
        end

        it 'accepts TLS 1.3 by default' do
          negotiated(on(host, "#{s_client} -tls1_3"), 'TLSv1.3')
        end

        it 'accepts TLS 1.2 by default' do
          negotiated(on(host, "#{s_client} -tls1_2"), 'TLSv1.2')
        end

        it 'refuses TLS 1.3 when ssl_protocols is TLSv1.2' do
          set_hieradata_on(host, hieradata.merge('simp_apache::ssl::ssl_protocols' => ['TLSv1.2']))
          apply_manifest_on(host, manifest, catch_failures: true)
          refused(on(host, "#{s_client} -tls1_3", acceptable_exit_codes: [1]), 'protocol version')
          negotiated(on(host, "#{s_client} -tls1_2"), 'TLSv1.2')
        end

        it 'offers only the TLS 1.3 suites in tls13_cipher_suites' do
          set_hieradata_on(host, hieradata.merge('simp_apache::ssl::tls13_cipher_suites' => ['TLS_AES_256_GCM_SHA384']))
          apply_manifest_on(host, manifest, catch_failures: true)
          negotiated(on(host, "#{s_client} -tls1_3 -ciphersuites TLS_AES_256_GCM_SHA384"), 'TLSv1.3')
          refused(on(host, "#{s_client} -tls1_3 -ciphersuites TLS_AES_128_GCM_SHA256", acceptable_exit_codes: [1]), 'handshake failure')
        end

        # TLS 1.3 has no renegotiation, so a <Location> that requires a client
        # certificate when the VirtualHost does not needs post-handshake auth.
        context 'with SSLVerifyClient require in a Location only' do
          let(:pha_manifest) do
            <<~MANIFEST
              include 'simp_apache'

              file { '/var/www/pha': ensure => 'directory' }
              file { '/var/www/pha/index.html':
                ensure  => 'file',
                content => "pha ok\\n",
              }

              simp_apache::site { 'pha_test':
                content => @(CONF)
                  Alias /pha /var/www/pha
                  <Directory "/var/www/pha">
                    Require all granted
                  </Directory>
                  <Location /pha>
                    SSLVerifyClient require
                  </Location>
                  | CONF
              }
            MANIFEST
          end
          let(:request) { "printf 'GET /pha/ HTTP/1.1\\r\\nHost: localhost\\r\\nConnection: close\\r\\n\\r\\n'" }

          it 'applies' do
            set_hieradata_on(host, hieradata.merge('simp_apache::ssl::sslverifyclient' => 'none'))
            apply_manifest_on(host, pha_manifest, catch_failures: true)
          end

          it 'renegotiates over TLS 1.2' do
            result = on(host, "#{request} | openssl s_client -connect localhost:443 #{client_auth} -quiet -tls1_2")
            expect(result.stdout).to match(%r{^HTTP/1\.1 200 })
            expect(result.stdout).to include('pha ok')
          end

          it 'serves a TLS 1.3 client that supports post-handshake auth (curl)' do
            result = on(host, "curl -sS --tlsv1.3 --cacert #{pki}/cacerts/cacerts.pem --cert #{pki}/public/#{host_fqdn}.pub " \
                              "--key #{pki}/private/#{host_fqdn}.pem --resolve #{host_fqdn}:443:127.0.0.1 https://#{host_fqdn}/pha/")
            expect(result.stdout).to include('pha ok')
          end

          it 'refuses a TLS 1.3 client without post-handshake auth (openssl s_client)' do
            result = on(host, "#{request} | openssl s_client -connect localhost:443 #{client_auth} -quiet -tls1_3")
            expect(result.stdout).to match(%r{^HTTP/1\.1 403 })
            expect(result.stdout).not_to include('pha ok')
          end
        end
      end
    end
  end
end
