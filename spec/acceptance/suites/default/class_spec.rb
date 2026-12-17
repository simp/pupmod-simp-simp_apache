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
        let(:s_client) do
          "echo | openssl s_client -connect localhost:443 -CAfile #{pki}/cacerts/cacerts.pem " \
            "-cert #{pki}/public/#{host_fqdn}.pub -key #{pki}/private/#{host_fqdn}.pem"
        end

        it 'accepts TLS 1.3 by default' do
          result = on(host, "#{s_client} -tls1_3")
          expect(result.stdout).to match(%r{^\s*Protocol\s*:\s*TLSv1\.3$})
        end

        it 'accepts TLS 1.2 by default' do
          result = on(host, "#{s_client} -tls1_2")
          expect(result.stdout).to match(%r{^\s*Protocol\s*:\s*TLSv1\.2$})
        end

        it 'refuses TLS 1.3 when ssl_protocols is TLSv1.2' do
          set_hieradata_on(host, hieradata.merge('simp_apache::ssl::ssl_protocols' => ['TLSv1.2']))
          apply_manifest_on(host, manifest, catch_failures: true)
          on(host, "#{s_client} -tls1_3", acceptable_exit_codes: [1])
          on(host, "#{s_client} -tls1_2")
        end

        it 'offers only the TLS 1.3 suites in tls13_cipher_suites' do
          set_hieradata_on(host, hieradata.merge('simp_apache::ssl::tls13_cipher_suites' => ['TLS_AES_256_GCM_SHA384']))
          apply_manifest_on(host, manifest, catch_failures: true)
          on(host, "#{s_client} -tls1_3 -ciphersuites TLS_AES_256_GCM_SHA384")
          on(host, "#{s_client} -tls1_3 -ciphersuites TLS_AES_128_GCM_SHA256", acceptable_exit_codes: [1])
        end
      end
    end
  end
end
