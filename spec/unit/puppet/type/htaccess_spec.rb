require 'spec_helper'

describe Puppet::Type.type(:htaccess) do
  let(:htaccess_type) { described_class }

  it 'requires <fully-qualified path>:<username> for the name param' do
    expect {
      htaccess_type.new(
        name: '/fully/qualified/path:username',
        password: 'badpassword',
      )
    }.not_to raise_error

    expect {
      htaccess_type.new(
        name: 'onefield',
        password: 'badpassword',
      )
    }.to raise_error(%r{name is missing either the path or the username. Name format must be 'path:username'})

    expect {
      htaccess_type.new(
        name: ':empty_first_field',
        password: 'badpassword',
      )
    }.to raise_error(%r{name is missing either the path or the username. Name format must be 'path:username'})

    expect {
      htaccess_type.new(
        name: 'empty_second_field:',
        password: 'badpassword',
      )
    }.to raise_error(%r{name is missing either the path or the username. Name format must be 'path:username'})

    expect {
      htaccess_type.new(
        name: 'not/fully/qualified/path:username',
        password: 'badpassword',
      )
    }.to raise_error(%r{File paths must be fully qualified, not not/fully/qualified/path})
  end

  it 'requires the password param' do
    expect { htaccess_type.new(name: '/fully/qualified/path:username') }.to raise_error(%r{You must specify password.})
  end

  describe 'password' do
    # Hashes of 'correct horse'
    md5 = '$1$saltsalt$qjXMvbEw8oaL.CzflDtaK/'
    apr1 = '$apr1$saltsalt$eXhQ4WXKpPVYrJEpmrEPV.'
    sha256 = '$5$saltsalt$myjXcpMpE2Ofk7fj9hqyNYSn6lmWG4Mqnjx.KIRRr4/'
    sha512 = '$6$saltsalt$hRM5XZ86KXEw9UOmjigeVqFgULtFB2sgpC9lXQDfMib3Zgw7mEiUvBJI2EplzfAqxL5Vvwp2scFtv/uamSo5z0'
    sha512_rounds = '$6$rounds=10000$saltsalt$EMCAJaVdD8QpgIn1w2Sq1C8/BIypyMaemdjCDgDu8NxiKn5cVOzQe8ZMNovWPPitzBG6NZOSXfpu45VIxD1OF0'
    bcrypt = '$2y$05$abcdefghijklmnopqrstuuHNbAKRhpaujgo33bRWs.NLUTJO3lOy2'

    let(:password) { 'correct horse' }
    let(:params) { { name: '/fully/qualified/path:username', password: password } }
    let(:resource) { htaccess_type.new(params) }
    let(:property) { resource.parameter(:password) }
    let(:md5_hash) { '$1$othersal$9rvseaSurxvHiLU2s2Jis1' }
    let(:sha512_hash) { '$6$othersalt$Vme7YuoVPcWV4.3nxCB/Rones1Q/C0lGqgKj1adhnnmBsolXdNhWURqSj8mhnnDc/CmKcbFUzwgDQ8p/B47da.' }
    let(:other_hash) { '$6$othersalt$EZtx4LFMZqJqpkDzicWTmsiow8KfL5uBgpazHAMx8kV.YQmlwOahpKARkeznLitkLjAyLHFY0Xn8S/r8bRpD/1' } # of 'battery staple'

    # Which hashes crypt can make depends on the host, so these tests use known
    # ones. The acceptance tests check real hashes.
    def stub_crypt(results)
      allow(property).to receive(:crypt) { |plain_text, salt| results[[plain_text, salt]] }
    end

    it 'is redacted in logs and reports' do
      expect(property.sensitive).to eq(true)
    end

    context 'when given plain text' do
      it 'is stored as a SHA-512 crypt hash of the password' do
        allow(property).to receive(:crypt).with(password, %r{\A\$6\$[0-9A-Za-z]{16}\z}).and_return(sha512_hash)

        expect(property.to_stored_hash).to eq(sha512_hash)
      end

      it 'uses a new salt each time' do
        salts = []
        allow(property).to receive(:crypt) { |_, salt|
          salts << salt
          sha512_hash
        }
        2.times { property.to_stored_hash }

        expect(salts.uniq.length).to eq(2)
      end

      it 'fails when the host cannot create a SHA-512 hash' do
        allow(property).to receive(:crypt).and_return('$6aEPTnyKi88Q')

        expect { property.to_stored_hash }.to raise_error(Puppet::Error, %r{could not create a SHA-512 hash})
      end

      { 'SHA-256' => sha256, 'SHA-512' => sha512, 'SHA-512 with rounds' => sha512_rounds, 'bcrypt' => bcrypt }.each do |scheme, hash|
        it "is in sync with a stored #{scheme} hash of the password" do
          stub_crypt([password, hash] => hash)

          expect(property.insync?(hash)).to eq(true)
        end
      end

      it 'is not in sync with a hash of another password' do
        stub_crypt([password, other_hash] => sha512_hash)

        expect(property.insync?(other_hash)).to eq(false)
      end

      it 'is not in sync with a SHA-1 hash of the password' do
        require 'digest/sha1'

        expect(property.insync?("{SHA}#{[Digest::SHA1.digest(password)].pack('m0')}")).to eq(false)
      end

      it 'is not in sync with an MD5 hash of the password' do
        stub_crypt([password, md5_hash] => md5_hash)

        expect(property.insync?(md5_hash)).to eq(false)
      end

      { nil => nil, :absent => nil, '' => nil, 'correct horse' => nil, '*0' => '*1', '$6$' => '*0', '$6$saltsalt$short' => sha512 }.each do |stored, result|
        it "is not in sync with #{stored.inspect}" do
          stub_crypt([password, stored] => result)

          expect(property.insync?(stored)).to eq(false)
        end
      end
    end

    { 'SHA-256' => sha256, 'SHA-512' => sha512, 'SHA-512 with rounds' => sha512_rounds, 'bcrypt' => bcrypt }.each do |scheme, hash|
      context "when given a #{scheme} hash" do
        let(:password) { hash }

        it 'is stored as given, without a warning' do
          # A hash of another password, which has the same scheme and length
          stub_crypt(['', hash] => "#{hash[0..-2]}.")

          expect(Puppet).not_to receive(:puppet_deprecation_warning)
          expect(property.to_stored_hash).to eq(hash)
        end

        it 'is only in sync with the same hash' do
          expect(property.insync?(hash)).to eq(true)
          expect(property.insync?(other_hash)).to eq(false)
        end
      end
    end

    context 'when given a {SHA} hash' do
      let(:password) { '{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=' }

      it 'is stored as given, with a deprecation warning' do
        expect(Puppet).to receive(:puppet_deprecation_warning).with(%r{unsalted SHA-1 and are deprecated}, anything)
        expect(property.to_stored_hash).to eq(password)
        expect(property.insync?(password)).to eq(true)
      end
    end

    { 'MD5' => md5, 'Apache MD5' => apr1 }.each do |scheme, hash|
      context "when given an #{scheme} hash" do
        let(:password) { hash }

        it 'fails when the entry is evaluated, not when it is declared' do
          expect { resource }.not_to raise_error
          expect { resource.retrieve }.to raise_error(Puppet::Error, %r{MD5 password hashes are not supported})
        end
      end
    end

    { 'truncated' => [sha512[0..-2], sha512], 'followed by a newline' => ["#{sha512}\n", sha512], 'empty' => ['$6$', '*0'] }.each do |problem, (hash, result)|
      context "when given a hash that is #{problem}" do
        let(:password) { hash }

        it 'fails without showing the hash' do
          stub_crypt(['', hash] => result)

          expect { resource.retrieve }.to raise_error(Puppet::Error) { |e|
            expect(e.message).to include('malformed')
            expect(e.message).not_to include(hash)
          }
        end
      end
    end

    context 'when the host does not support the scheme' do
      let(:password) { '$y$j9T$F5Jx5fExrKuPp53xLKQ..1$X3DX6M94c7o.9agCG9G317fhZg9SqC.5i5rd.RhAtQ7' }

      it 'fails when the entry is evaluated' do
        stub_crypt(['', password] => nil)

        expect { resource.retrieve }.to raise_error(Puppet::Error, %r{does not support it})
      end
    end

    context 'when the entry is removed' do
      { 'a {SHA} hash' => '{SHA}yLo2mwINaPQsTgevY0gyfH9mxk4=', 'an MD5 hash' => md5 }.each do |problem, hash|
        it "accepts #{problem} without a warning" do
          params.merge!(password: hash, ensure: 'absent')
          allow(resource.provider).to receive(:exists?).and_return(false)

          expect(Puppet).not_to receive(:puppet_deprecation_warning)
          expect { resource.retrieve }.not_to raise_error
        end
      end
    end
  end
end
