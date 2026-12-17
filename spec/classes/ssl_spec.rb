require 'spec_helper'

describe 'simp_apache::ssl' do
  context 'supported operating systems' do
    on_supported_os.each do |os, os_facts|
      context "on #{os}" do
        let(:facts) do
          os_facts
        end

        context 'with default parameters' do
          it { is_expected.to compile.with_all_deps }
          it { is_expected.to create_class('simp_apache') }
          it { is_expected.to create_class('simp_apache::ssl') }
          it { is_expected.not_to create_iptables__listen__tcp_stateful('allow_https') }
          it { is_expected.not_to create_class('pki') }
          it { is_expected.not_to create_pki__copy('simp_apache') }
          it { is_expected.not_to contain_class('haveged') }
          it { is_expected.not_to contain_class('rngd') }
          it { is_expected.to contain_file('/etc/httpd/conf.d/ssl.conf').with_content(%r{^SSLProtocol \+TLSv1\.2 \+TLSv1\.3$}) }
          it { is_expected.to contain_file('/etc/httpd/conf.d/ssl.conf').with_content(%r{^SSLCipherSuite DEFAULT:!MEDIUM$}) }
          it { is_expected.to contain_file('/etc/httpd/conf.d/ssl.conf').without_content(%r{^SSLCipherSuite TLSv1\.3}) }
        end

        context 'with ssl_protocols = [TLSv1.2]' do
          let(:params) { { ssl_protocols: ['TLSv1.2'] } }

          it { is_expected.to contain_file('/etc/httpd/conf.d/ssl.conf').with_content(%r{^SSLProtocol \+TLSv1\.2$}) }
        end

        context 'with ssl_protocols containing prefixed entries' do
          let(:params) { { ssl_protocols: ['all', '-SSLv3', '-TLSv1', '-TLSv1.1'] } }

          it { is_expected.to contain_file('/etc/httpd/conf.d/ssl.conf').with_content(%r{^SSLProtocol all -SSLv3 -TLSv1 -TLSv1\.1$}) }
        end

        context 'with tls13_cipher_suites set' do
          let(:params) { { tls13_cipher_suites: ['TLS_AES_256_GCM_SHA384', 'TLS_AES_128_GCM_SHA256'] } }

          it { is_expected.to compile.with_all_deps }
          it { is_expected.to contain_file('/etc/httpd/conf.d/ssl.conf').with_content(%r{^SSLCipherSuite DEFAULT:!MEDIUM\nSSLCipherSuite TLSv1\.3 TLS_AES_256_GCM_SHA384:TLS_AES_128_GCM_SHA256$}) }
        end

        context 'with tls13_cipher_suites = []' do
          let(:params) { { tls13_cipher_suites: [] } }

          it { is_expected.to compile.and_raise_error(%r{parameter 'tls13_cipher_suites' expects size to be at least 1, got 0}) }
        end

        context 'tls13_cipher_suites warnings' do
          let(:logs) { [] }
          let(:warnings) { logs.select { |l| l.level == :warning }.map(&:message) }

          before(:each) { Puppet::Util::Log.newdestination(Puppet::Test::LogCollector.new(logs)) }
          after(:each) { Puppet::Util::Log.close_all }

          {
            'TLS 1.3 enabled by default' => [{}, nil],
            'TLS 1.3 enabled through all' => [{ ssl_protocols: ['all', '-SSLv3'] }, nil],
            'TLS 1.3 not in ssl_protocols' => [{ ssl_protocols: ['TLSv1.2'] }, %r{does not enable TLSv1\.3}],
            'TLS 1.3 removed after all' => [{ ssl_protocols: ['all', '-TLSv1.3'] }, %r{does not enable TLSv1\.3}],
            'default vhost disabled' => [{ enable_default_vhost: false }, %r{'enable_default_vhost' is false}],
          }.each do |desc, (extra, warning)|
            context "with #{desc}" do
              let(:params) { { tls13_cipher_suites: ['TLS_AES_256_GCM_SHA384'] }.merge(extra) }

              it do
                is_expected.to compile.with_all_deps
                if warning
                  expect(warnings).to include(match(warning))
                else
                  expect(warnings.grep(%r{tls13_cipher_suites})).to be_empty
                end
              end
            end
          end

          context 'without tls13_cipher_suites and TLS 1.3 disabled' do
            let(:params) { { ssl_protocols: ['TLSv1.2'] } }

            it do
              is_expected.to compile.with_all_deps
              expect(warnings.grep(%r{tls13_cipher_suites})).to be_empty
            end
          end
        end

        context 'firewall = true' do
          let(:params) { { firewall: true } }

          it { is_expected.to compile.with_all_deps }
          it { is_expected.to create_class('simp_apache') }
          it { is_expected.to create_class('simp_apache::ssl') }
          it { is_expected.to create_iptables__listen__tcp_stateful('allow_https') }
          it { is_expected.not_to create_class('pki') }
          it { is_expected.not_to create_pki__copy('simp_apache') }
        end

        context 'pki = simp' do
          let(:params) { { pki: 'simp' } }

          it { is_expected.to compile.with_all_deps }
          it { is_expected.to create_class('simp_apache') }
          it { is_expected.to create_class('simp_apache::ssl') }
          it { is_expected.not_to create_iptables__listen__tcp_stateful('allow_https') }
          it { is_expected.to contain_class('pki') }
          it { is_expected.to create_pki__copy('simp_apache') }
          it { is_expected.to create_file('/etc/pki/simp_apps/simp_apache/x509') }
        end

        context 'with haveged = false' do
          let(:params) { { haveged: false } }

          it { is_expected.not_to contain_class('haveged') }
        end

        context 'with haveged = true (deprecated)' do
          let(:params) { { haveged: true } }

          it { is_expected.to compile.with_all_deps }
          it { is_expected.to contain_class('haveged') }
          it { is_expected.not_to contain_class('rngd') }
        end

        context 'with rngd = true' do
          let(:params) { { rngd: true } }

          it { is_expected.to compile.with_all_deps }
          it { is_expected.to contain_class('rngd') }
          it { is_expected.to contain_package('rng-tools') }
          it { is_expected.not_to contain_service('rngd') }
          it { is_expected.not_to contain_class('haveged') }
        end
      end
    end
  end
end
