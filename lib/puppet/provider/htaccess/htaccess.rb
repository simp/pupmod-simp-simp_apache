Puppet::Type.type(:htaccess).provide :htaccess do
  require 'fileutils'
  require 'securerandom'

  desc 'Htaccess provider'

  HTACCESS_EDIT_MSG = '# This file managed by Puppet. Please do not edit by hand!'.freeze

  HTACCESS_BCRYPT_COST = 10
  HTACCESS_BCRYPT_REGEX = %r{\A\$2[aby]\$\d{2}\$[./A-Za-z0-9]{53}\z}.freeze
  HTACCESS_HASH_REGEX = Regexp.union(
    %r{\A\{SHA\}},
    HTACCESS_BCRYPT_REGEX,
    %r{\A\$(?:apr1|1)\$[^$:\s]{1,8}\$[./A-Za-z0-9]{22}\z},
    %r{\A\$5\$(?:rounds=\d+\$)?[^$:\s]{1,16}\$[./A-Za-z0-9]{43}\z},
    %r{\A\$6\$(?:rounds=\d+\$)?[^$:\s]{1,16}\$[./A-Za-z0-9]{86}\z},
    %r{\A\$g?y\$[./A-Za-z0-9]+\$[./A-Za-z0-9]*\$[./A-Za-z0-9]{43}\z},
  )

  # Return the value to store in the file for a password: a value that is
  # already hashed is returned as is, and plain text is hashed with bcrypt.
  def hash_passwd(password)
    return password if HTACCESS_HASH_REGEX.match?(password)

    # A bcrypt salt is 128 bits: 21 characters of 6 bits each, and a last one
    # that only carries 2 bits.
    alphabet = ['.', '/', *'A'..'Z', *'a'..'z', *'0'..'9']
    salt = Array.new(21) { alphabet.sample(random: SecureRandom) }.join
    salt += ['.', 'O', 'e', 'u'].sample(random: SecureRandom)

    hashed = password.crypt("$2y$#{HTACCESS_BCRYPT_COST}$#{salt}")
    raise Puppet::Error, 'crypt(3) on this system does not support bcrypt' unless HTACCESS_BCRYPT_REGEX.match?(hashed)

    hashed
  end

  # Whether the stored value `current` satisfies the `desired` password
  def passwd_insync?(current, desired)
    return current == desired if HTACCESS_HASH_REGEX.match?(desired)

    HTACCESS_BCRYPT_REGEX.match?(current.to_s) && desired.crypt(current) == current
  end

  def create_target
    target = @resource[:name].split(':').first
    @resource[:name].split(':').last

    FileUtils.touch(target)
    FileUtils.chmod(0o640, target)
    FileUtils.chown('root', 'root', target)
  end

  def target_exist?
    target = @resource[:name].split(':').first
    @resource[:name].split(':').last

    File.exist?(target)
  end

  def mod_target(mod_type)
    target = @resource[:name].split(':').first
    username = @resource[:name].split(':').last

    begin
      target_exist? or create_target

      tmpname = "#{File.dirname(target)}/.#{File.basename(target)}.htpasswd.tmp"
      File.open(tmpname, 'w+') do |outfile|
        FileUtils.chmod(0o600, tmpname)

        File.open(target, 'r') do |fh|
          # Check for the edit message and add if necessary.
          if fh.eof?
            outfile.puts(HTACCESS_EDIT_MSG)
          elsif !fh.readline.chomp.eql?(HTACCESS_EDIT_MSG)
            outfile.puts(HTACCESS_EDIT_MSG)
            fh.rewind
          else
            fh.rewind
          end

          if mod_type.eql?('create')
            fh.each do |line|
              line.chomp!
              outfile.puts(line)
            end
            outfile.puts("#{username}:#{hash_passwd(@resource[:password])}")
          elsif mod_type.eql?('modify')
            fh.rewind
            fh.each do |line|
              line.chomp!
              (l_uname,) = line.split(':')

              if l_uname.eql?(username)
                outfile.puts("#{username}:#{hash_passwd(@resource[:password])}")
              else
                outfile.puts(line)
              end
            end
          elsif mod_type.eql?('delete')
            fh.rewind
            fh.each do |line|
              line.chomp!
              unless line.split(':').first.eql?(username)
                outfile.puts(line)
              end
            end
          end
        end
      end
      FileUtils.cp(tmpname, target)
      FileUtils.rm(tmpname)
    rescue => e
      raise Puppet::Error, e.message
    end
  end

  def create
    mod_target('create')
  end

  def destroy
    mod_target('delete')
  end

  def passwd_sync
    mod_target('modify')
    nil
  end

  def exists?
    target = @resource[:name].split(':').first
    username = @resource[:name].split(':').last

    begin
      File.read(target).lines(chomp: true).each do |line|
        if line.split(':').first.eql?(username)
          return true
        end
      end

      false
    rescue => e
      raise Puppet::Error, e.message
    end
  end

  def passwd_retrieve
    target = @resource[:name].split(':').first
    username = @resource[:name].split(':').last

    begin
      target_exist? or return nil

      File.read(target).lines(chomp: true).each do |line|
        (l_uname, l_pass) = line.split(':')

        if l_uname.eql?(username)
          return l_pass
        end
      end
    rescue => e
      raise Puppet::Error, e.message
    end

    nil
  end
end
