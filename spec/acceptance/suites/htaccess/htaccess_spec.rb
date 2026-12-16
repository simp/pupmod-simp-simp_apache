require 'spec_helper_acceptance'

test_name 'htaccess type/provider'

hosts.each do |host|
  describe "htaccess type/provider for #{host}" do
    let(:htaccess_file) { '/root/htaccess.txt' }
    let(:file_resource) { "file { '#{htaccess_file}': ensure => file }" }
    let(:plain_text_user) { %(htaccess { '#{htaccess_file}:user1': password => "user1's password" }) }
    let(:sha1_user) { "htaccess { '#{htaccess_file}:user2': password => '{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=' }" }
    let(:sha512_user) { "htaccess { '#{htaccess_file}:user3': password => '#{sha512_hash}' }" }
    let(:sha512_hash) { '$6$saltsalt$9xvyNeM4Gi8lM.7ichtIkFEmQrtj5QPgtTAjefJESpOjvBxDNg9vgiD39U85vhSTpFuJ9c4QQxxCWDXfnnbgh.' }
    let(:manifest) { [file_resource, plain_text_user, sha1_user, sha512_user].join("\n") }

    def entry(host, user)
      on(host, "grep '^#{user}:' #{htaccess_file}").stdout.strip
    end

    # htpasswd checks a password with the same library call as httpd
    def login(host, user, password, acceptable_exit_codes = [0])
      on(host, %(htpasswd -vb #{htaccess_file} #{user} "#{password}"), acceptable_exit_codes: acceptable_exit_codes)
    end

    before(:all) do
      on(host, 'dnf install -y httpd-tools')
      on(host, 'rm -f /root/htaccess.txt')
    end

    it 'requires file resource' do
      apply_manifest_on(host, plain_text_user, expect_failures: true) do |result|
        expect(result.stderr).to match(%r{You must declare a 'file' object to manage /root/htaccess.txt!}m)
      end
    end

    it 'previews new entries with --noop before the file exists' do
      result = apply_manifest_on(host, manifest, catch_failures: true, noop: true)

      expect(result.output).to match(%r{File\[/root/htaccess.txt\]/ensure: .*\(noop\)})
      expect(result.output).to match(%r{Htaccess\[/root/htaccess.txt:user1\]/ensure: .*\(noop\)})
      on(host, "test ! -e #{htaccess_file}")
    end

    it 'adds entries that can log in' do
      result = apply_manifest_on(host, manifest, catch_failures: true)

      expect(result.output).to match(%r{Htaccess\[/root/htaccess.txt:user2\]: '\{SHA\}' password hashes .* are deprecated})
      expect(on(host, "head -1 #{htaccess_file}").stdout.strip).to eq('# This file managed by Puppet. Please do not edit by hand!')
      expect(entry(host, 'user1')).to match(%r{\Auser1:\$6\$})
      expect(entry(host, 'user2')).to eq('user2:{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=')
      expect(entry(host, 'user3')).to eq("user3:#{sha512_hash}")

      login(host, 'user1', "user1's password")
      login(host, 'user1', 'wrong', [3])
      login(host, 'user3', "user3's password")
    end

    it 'is idempotent' do
      apply_manifest_on(host, manifest, catch_changes: true)
    end

    it 'replaces a SHA-1 hash of a plain text password once' do
      on(host, "sed -i 's|^user1:.*|user1:{SHA}CLub7iwpjkqz0enKLoRcbiDtUCo=|' #{htaccess_file}")
      login(host, 'user1', "user1's password")

      result = apply_manifest_on(host, manifest, catch_failures: true)
      expect(result.output).to include('password: changed [redacted] to [redacted]')
      expect(result.output).not_to include("user1's password")
      expect(entry(host, 'user1')).to match(%r{\Auser1:\$6\$})
      login(host, 'user1', "user1's password")

      apply_manifest_on(host, manifest, catch_changes: true)
    end

    it 'leaves entries alone when they are no longer declared' do
      apply_manifest_on(host, [file_resource, plain_text_user].join("\n"), catch_changes: true)
      expect(entry(host, 'user3')).to eq("user3:#{sha512_hash}")
    end

    it 'fails only the entry that has an MD5 hash' do
      md5 = "htaccess { '#{htaccess_file}:user4': password => '$1$saltsalt$qjXMvbEw8oaL.CzflDtaK/' }"
      user5 = %(htaccess { '#{htaccess_file}:user5': password => "user5's password" })

      result = apply_manifest_on(host, [file_resource, md5, user5].join("\n"), expect_failures: true)
      expect(result.stderr).to match(%r{user4\].*MD5 password hashes are not supported})
      on(host, "grep '^user4:' #{htaccess_file}", acceptable_exit_codes: [1])
      login(host, 'user5', "user5's password")
    end

    it 'removes entries' do
      absent = ['user1', 'user2'].map { |user| "htaccess { '#{htaccess_file}:#{user}': ensure => absent, password => '{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=' }" }

      result = apply_manifest_on(host, [file_resource, *absent].join("\n"), catch_failures: true)
      expect(result.output).not_to include('password hashes are unsalted')
      on(host, "grep -E '^user(1|2):' #{htaccess_file}", acceptable_exit_codes: [1])
      expect(entry(host, 'user3')).to eq("user3:#{sha512_hash}")
    end
  end
end
