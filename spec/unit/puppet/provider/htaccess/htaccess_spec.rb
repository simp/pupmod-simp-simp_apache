require 'spec_helper'
require 'tempfile'

describe Puppet::Type.type(:htaccess).provider(:htaccess) do
  let(:provider_class) { described_class }

  let(:htaccess_file) do
    tmp = Tempfile.new('htaccess_tmp')
    htaccess_file = tmp.path
    tmp.close!
    htaccess_file
  end
  let(:user1) { 'user1' }
  let :resource do
    Puppet::Type::Htaccess.new(
      { name: "#{htaccess_file}:#{user1}", password: "#{user1}'s password" },
    )
  end

  # A hash of "user1's password", and the one that is stored for that plain text
  let(:user1_sha512) { '$6$saltsalt$1tBQhejatnbj2H4TyfNwVZO3l/OIe5UCsovvNZ9R1qMZY.vakOTTewmCb3ZZfOVpGPbS7.2ZQmE7mjevo0Xeg1' }

  before :each do
    # The hashes that crypt can make depend on the host
    allow(resource.parameter(:password)).to receive(:crypt).with("user1's password", %r{\A\$6\$}).and_return(user1_sha512)
    allow(FileUtils).to receive(:chown).and_return(true) # can't chown root:root
  end

  after :each do
    FileUtils.rm_f(htaccess_file)
  end

  context 'when creating htaccess file' do
    let :provider do
      provider_class.new(resource)
    end

    it 'does not exist' do
      expect { provider.exists? }.to raise_error(%r{No such file or directory .*#{htaccess_file}})
      expect(provider.passwd_retrieve).to be_nil
    end

    it 'does not exist when the catalog has a file resource that will create the file' do
      catalog = Puppet::Resource::Catalog.new
      catalog.add_resource(Puppet::Type.type(:file).new(path: htaccess_file, ensure: 'file'), resource)

      expect(provider.exists?).to eq(false)
    end

    it 'does not create the file when the password cannot be hashed' do
      resource[:password] = '$1$saltsalt$qjXMvbEw8oaL.CzflDtaK/'

      expect { provider.create }.to raise_error(Puppet::Error, %r{MD5 password hashes are not supported})
      expect(File.exist?(htaccess_file)).to eq(false)
    end

    it 'creates htaccess file with banner and one user entry' do
      provider.create
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        user1:#{user1_sha512}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
      expect(provider.passwd_retrieve).to eq(user1_sha512)
    end
  end

  context 'when adding to htaccess file with banner' do
    let :provider do
      provider_class.new(resource)
    end

    it 'adds user entry to end of htaccess file' do
      File.open(htaccess_file, 'w') do |file|
        file.puts('# This file managed by Puppet. Please do not edit by hand!')
        file.puts('anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead')
      end

      provider.create
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead
        user1:#{user1_sha512}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
      expect(provider.passwd_retrieve).to eq(user1_sha512)
    end
  end

  context 'when adding to htaccess file missing banner' do
    let :provider do
      provider_class.new(resource)
    end

    it 'adds banner and user entry to htaccess file' do
      File.open(htaccess_file, 'w') do |file|
        file.puts('anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead')
      end

      provider.create
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead
        user1:#{user1_sha512}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
      expect(provider.passwd_retrieve).to eq(user1_sha512)
    end
  end

  context 'when adding to htaccess file using hashed password' do
    let :resource2 do
      Puppet::Type::Htaccess.new(
        { name: "#{htaccess_file}:#{user1}", password: '{SHA}CLub7iwpjkqz0enKLoRcbiDtUCo=' },
      )
    end

    let :provider do
      provider_class.new(resource2)
    end

    before(:each) { allow(Puppet).to receive(:puppet_deprecation_warning) }

    it 'adds user entry using pre-hashed password to htaccess file' do
      provider.create
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        user1:{SHA}CLub7iwpjkqz0enKLoRcbiDtUCo=
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
      expect(provider.passwd_retrieve).to eq('{SHA}CLub7iwpjkqz0enKLoRcbiDtUCo=')
    end
  end

  context 'when updating htaccess file' do
    let :provider do
      provider_class.new(resource)
    end

    it 'replaces password of user entry in htaccess file' do
      File.open(htaccess_file, 'w') do |file|
        file.puts("#{user1}:{SHA}deadbeefdeadbeefdeadbeefdead")
      end

      provider.passwd_sync
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        user1:#{user1_sha512}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
      expect(provider.passwd_retrieve).to eq(user1_sha512)
    end
  end

  context 'when removing user entry from htaccess file' do
    let :provider do
      provider_class.new(resource)
    end

    it 'removes user entry in htaccess file' do
      File.open(htaccess_file, 'w') do |file|
        file.puts('user0:{SHA}deadbeefdeadbeefdeadbeefdead')
        file.puts("#{user1}:{SHA}deadbeefdeadbeefdeadbeefdead")
        file.puts('user2:{SHA}deadbeefdeadbeefdeadbeefdead')
      end

      provider.destroy
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        user0:{SHA}deadbeefdeadbeefdeadbeefdead
        user2:{SHA}deadbeefdeadbeefdeadbeefdead
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(false)
      expect(provider.passwd_retrieve).to be_nil
    end
  end
end
