require 'spec_helper_acceptance'

test_name 'htaccess type/provider'

hosts.each do |host|
  describe "htaccess type/provider for #{host}" do
    # rubocop:disable RSpec/IndexedLet
    let(:manifest1) do
      <<~EOM
        htaccess { 'user1': name => '/root/htaccess.txt:user1', password => "user1's password" }
        htaccess { 'user2': name => '/root/htaccess.txt:user2', password => "{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=" }
      EOM
    end

    let(:manifest2) do
      <<~EOM
        file { '/root/htaccess.txt': ensure => present }
        htaccess { 'user1': name => '/root/htaccess.txt:user1', password => "user1's password" }
        htaccess { 'user2': name => '/root/htaccess.txt:user2', password => "{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=" }
      EOM
    end

    let(:manifest3) do
      <<~EOM
        file { '/root/htaccess.txt': ensure => present }
        htaccess { 'user1': name => '/root/htaccess.txt:user1', password => "user1's password", ensure=>absent }
        htaccess { 'user2': name => '/root/htaccess.txt:user2', password => "{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=", ensure=>absent }
        htaccess { 'user3': name => '/root/htaccess.txt:user3', password => "user3's password" }
      EOM
    end
    # rubocop:enable RSpec/IndexedLet

    it 'requires file resource' do
      apply_manifest_on(host, manifest1, expect_failures: true) do
        expect(stderr).to match(%r{You must declare a 'file' object to manage /root/htaccess.txt!}m)
      end
    end

    it 'works with no errors' do
      apply_manifest_on(host, manifest2, catch_failures: true)

      on host, 'cat /root/htaccess.txt', acceptable_exit_codes: 0 do
        lines = stdout.split("\n")
        expect(lines.size).to eq(3)
        expect(lines.first).to eq('# This file managed by Puppet. Please do not edit by hand!')
        # The order of entries is non-deterministic, so test with regex:
        expect(stdout).to match(%r{^user1:\$2y\$10\$[./A-Za-z0-9]{53}$})
        expect(stdout).to match(%r{^user2:{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=$})
      end
    end

    it 'is idempotent' do
      apply_manifest_on(host, manifest2, catch_changes: true)
    end

    it 'is be ensurable' do
      apply_manifest_on(host, manifest3, catch_failures: true)

      on host, 'cat /root/htaccess.txt', acceptable_exit_codes: 0 do
        expect(stdout).to match(
          %r{\A# This file managed by Puppet\. Please do not edit by hand!\nuser3:\$2y\$10\$[./A-Za-z0-9]{53}\n\z},
        )
      end
    end

    it 'replaces a SHA-1 entry without logging the password' do
      manifest = <<~EOM
        file { '/root/htaccess.txt': ensure => present }
        htaccess { '/root/htaccess.txt:user3': password => "user3's password" }
      EOM
      on host, "echo 'user3:{SHA}UJWYsWH31uLIUPa4iazyItrNbys=' > /root/htaccess.txt"

      apply_manifest_on(host, manifest, expect_changes: true) do
        expect(stdout + stderr).not_to include("user3's password")
      end
      on host, 'cat /root/htaccess.txt' do
        expect(stdout).to match(%r{^user3:\$2y\$10\$})
      end
      apply_manifest_on(host, manifest, catch_changes: true)
    end
  end
end
