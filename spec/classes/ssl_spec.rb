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

          it { is_expected.not_to compile }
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
