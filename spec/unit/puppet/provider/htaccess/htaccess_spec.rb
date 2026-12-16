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
  let(:bcrypt_regex) { %r{\A\$2y\$10\$[./A-Za-z0-9]{53}\z} }
  let :resource do
    Puppet::Type::Htaccess.new(
      { name: "#{htaccess_file}:#{user1}", password: "#{user1}'s password" },
    )
  end

  # The OpenVox agent packages use the system's crypt(3), which supports bcrypt,
  # but not every Ruby build used to run these tests does.
  before :each, :bcrypt do
    setting = '$2y$04$abcdefghijklmnopqrstuu'
    result = begin
      'password'.crypt(setting)
             rescue SystemCallError => e
               e.class.name
    end
    skip "String#crypt does not support bcrypt here (returned #{result.inspect})" unless result.start_with?(setting[0, 28])
  end

  before :each do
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

    it 'creates htaccess file with banner and one user entry', :bcrypt do
      provider.create
      stored = provider.passwd_retrieve
      expect(stored).to match(bcrypt_regex)
      expect("user1's password".crypt(stored)).to eq(stored)
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        user1:#{stored}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
    end
  end

  context 'when adding to htaccess file with banner' do
    let :provider do
      provider_class.new(resource)
    end

    it 'adds user entry to end of htaccess file', :bcrypt do
      File.open(htaccess_file, 'w') do |file|
        file.puts('# This file managed by Puppet. Please do not edit by hand!')
        file.puts('anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead')
      end

      provider.create
      stored = provider.passwd_retrieve
      expect(stored).to match(bcrypt_regex)
      expect("user1's password".crypt(stored)).to eq(stored)
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead
        user1:#{stored}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
    end
  end

  context 'when adding to htaccess file missing banner' do
    let :provider do
      provider_class.new(resource)
    end

    it 'adds banner and user entry to htaccess file', :bcrypt do
      File.open(htaccess_file, 'w') do |file|
        file.puts('anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead')
      end

      provider.create
      stored = provider.passwd_retrieve
      expect(stored).to match(bcrypt_regex)
      expect("user1's password".crypt(stored)).to eq(stored)
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        anotheruser:{SHA}deadbeefdeadbeefdeadbeefdead
        user1:#{stored}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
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

    it 'replaces password of user entry in htaccess file', :bcrypt do
      File.open(htaccess_file, 'w') do |file|
        file.puts("#{user1}:{SHA}deadbeefdeadbeefdeadbeefdead")
      end

      provider.passwd_sync
      stored = provider.passwd_retrieve
      expect(stored).to match(bcrypt_regex)
      expect("user1's password".crypt(stored)).to eq(stored)
      expected = <<~EOM
        # This file managed by Puppet. Please do not edit by hand!
        user1:#{stored}
      EOM
      expect(IO.read(htaccess_file)).to eq(expected)
      expect(provider.exists?).to eq(true)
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

  context 'when hashing passwords' do
    let(:provider) { provider_class.new(resource) }

    {
      'bcrypt $2y$' => '$2y$05$abcdefghijklmnopqrstuuxhpJintcne29AjjSnu7lR3mwsFgZFy.',
      'bcrypt $2a$' => '$2a$05$abcdefghijklmnopqrstuuxhpJintcne29AjjSnu7lR3mwsFgZFy.',
      'bcrypt $2b$' => '$2b$05$abcdefghijklmnopqrstuuxhpJintcne29AjjSnu7lR3mwsFgZFy.',
      'apr1' => '$apr1$abcdefgh$82JubPF2dQkt1tVfvLnXS.',
      'MD5 crypt' => '$1$abcdefgh$znAnv9M.XU2pRYfmSs46h/',
      'SHA-256 crypt' => '$5$abcdefgh$sI6g8tHKrJ6RX7w.YoN9B7a/5wK5jYEOMmMnt3tPl0/',
      'SHA-512 crypt' => '$6$abcdefgh$D7W7qyozKBT.t6FD3DVYHvADbIO0eSyI4.p20LaEUjro8PqTGYYo/EQcuNjhFbzo9Yg5ir1KIEqFY/yJpgFph0',
      'SHA-512 crypt with rounds' => '$6$rounds=5000$abcdefgh$D7W7qyozKBT.t6FD3DVYHvADbIO0eSyI4.p20LaEUjro8PqTGYYo/EQcuNjhFbzo9Yg5ir1KIEqFY/yJpgFph0',
      'yescrypt' => '$y$j9T$abcdefgh$9WNEpu8Mx2S4KNGvbVWKM6clOSoY6.YEl7AYF4DGV04',
      'gost-yescrypt' => '$gy$j9T$abcdefgh$CiTibHdBM/5r3qmg1i0DxivDn1U977EDVDgQAyycj9/',
      'SHA-1' => '{SHA}CLub7iwpjkqz0enKLoRcbiDtUCo=',
    }.each do |format, hash|
      it "passes through a #{format} hash" do
        expect(provider.hash_passwd(hash)).to eq(hash)
        expect(provider.passwd_insync?(hash, hash)).to be(true)
        expect(provider.passwd_insync?('{SHA}deadbeefdeadbeefdeadbeefdead', hash)).to be(false)
        expect(provider.passwd_insync?(nil, hash)).to be(false)
      end
    end

    # The second is the shape of a DES crypt hash, but also of a password
    ['$2y$10$tooshort', 'abcdefghijklm', '$apr1$', "$apr1$abcdefgh$82JubPF2dQkt1tVfvLnXS.\n"].each do |password|
      it "hashes #{password.inspect} as plain text", :bcrypt do
        expect(provider.hash_passwd(password)).to match(bcrypt_regex)
      end
    end

    it 'uses a different salt each time', :bcrypt do
      expect(provider.hash_passwd('password')).not_to eq(provider.hash_passwd('password'))
    end

    it 'fails when crypt(3) does not support bcrypt' do
      password = +'password'
      allow(password).to receive(:crypt).and_return('*0')
      expect { provider.hash_passwd(password) }.to raise_error(Puppet::Error, %r{does not support bcrypt})
    end

    it 'accepts only a bcrypt hash of the same plain text password as in sync', :bcrypt do
      hash = '$2y$05$abcdefghijklmnopqrstuuxhpJintcne29AjjSnu7lR3mwsFgZFy.'
      expect(provider.passwd_insync?(hash, "user1's password")).to be(true)
      expect(provider.passwd_insync?(hash, 'another password')).to be(false)
      expect(provider.passwd_insync?('{SHA}CLub7iwpjkqz0enKLoRcbiDtUCo=', "user1's password")).to be(false)
      expect(provider.passwd_insync?(nil, "user1's password")).to be(false)
    end
  end
end
