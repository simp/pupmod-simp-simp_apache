require 'spec_helper'

describe 'simp_apache::conf' do
  context 'supported operating systems' do
    on_supported_os.each do |os, os_facts|
      context "on #{os}" do
        let(:facts) do
          os_facts
        end

        let(:pre_condition) do
          <<~SIMPLIB_IPADDRESSES
            function simplib::ipaddresses {
              ['10.0.2.15','127.0.0.1']
            }
          SIMPLIB_IPADDRESSES
        end

        let(:expected_dir) do
          File.join(File.dirname(__FILE__), 'expected')
        end

        context 'with default parameters' do
          it { is_expected.to compile.with_all_deps }
          it { is_expected.to create_class('simp_apache::conf') }
          it { is_expected.not_to create_iptables__listen__tcp_stateful('allow_http') }
          it { is_expected.not_to create_rsyslog__rule__local('XX_apache_error') }
          it { is_expected.not_to create_rsyslog__rule__local('YY_apache_access') }
          it do
            expected_file = File.join(expected_dir, "httpd.conf_default_el#{facts[:os][:release][:major]}")
            is_expected.to create_file('/etc/httpd/conf/httpd.conf').with(
              owner: 'root',
              group: 'apache',
              mode: '0640',
              content: IO.read(expected_file),
            )
          end
        end

        context 'with default parameters' do
          it 'writes no MPM settings' do
            is_expected.not_to create_file('/etc/httpd/conf/httpd.conf').with_content(%r{<IfModule (prefork|worker|event)\.c>})
          end
        end

        context 'with MPM settings' do
          let(:params) do
            {
              'prefork_maxclients' => 3000,
              'prefork_maxrequestsperchild' => 4000,
              'worker_maxclients' => 3000,
              'worker_threadsperchild' => 25,
              'event_threadsperchild' => 100,
              'event_maxrequestworkers' => 2000,
              'event_maxconnectionsperchild' => 0,
            }
          end

          it { is_expected.to compile.with_all_deps }

          it 'writes only the directives that are set and the limits they need, after the MPMs are loaded' do
            is_expected.to create_file('/etc/httpd/conf/httpd.conf').with_content(
              %r{
                ^Include\ conf\.modules\.d/\*\.conf\n\n
                <IfModule\ prefork\.c>\n
                ServerLimit\ +3000\n
                MaxClients\ +3000\n
                MaxRequestsPerChild\ +4000\n
                </IfModule>\n\n
                <IfModule\ worker\.c>\n
                ServerLimit\ +120\n
                ThreadsPerChild\ +25\n
                MaxClients\ +3000\n
                </IfModule>\n\n
                <IfModule\ event\.c>\n
                ThreadLimit\ +100\n
                ServerLimit\ +20\n
                ThreadsPerChild\ +100\n
                MaxRequestWorkers\ +2000\n
                MaxConnectionsPerChild\ +0\n
                </IfModule>\n\n
                Include\ conf\.d/
              }x,
            )
          end
        end

        context 'with a ServerLimit too low for the other settings' do
          let(:params) { { 'event_serverlimit' => 16, 'event_maxrequestworkers' => 3000 } }

          it 'keeps it, so Apache lowers the other settings to fit' do
            is_expected.to compile.with_all_deps
            is_expected.to create_file('/etc/httpd/conf/httpd.conf').with_content(%r{<IfModule event\.c>\nServerLimit +16\nMaxRequestWorkers +3000\n</IfModule>})
          end
        end

        context 'firewall = true' do
          let(:params) { { 'firewall' => true } }

          it { is_expected.to compile.with_all_deps }
          it { is_expected.to create_class('iptables') }
          it { is_expected.to create_class('simp_apache::conf') }
          it { is_expected.to create_iptables__listen__tcp_stateful('allow_http') }
        end

        context 'syslog = true' do
          let(:params) { { 'syslog' => true } }

          it { is_expected.to compile.with_all_deps }
          it { is_expected.to create_class('simp_apache::conf') }
          it { is_expected.to create_class('rsyslog') }
          it { is_expected.to create_rsyslog__rule__local('XX_apache_error') }
          it { is_expected.to create_rsyslog__rule__local('YY_apache_access') }
        end
      end
    end
  end
end
