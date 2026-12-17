Puppet::Type.newtype(:htaccess) do
  @doc = "Manages the contents of htaccess files using the htpasswd command.
          Right now the $namevar must be a path/user combination as
          documented under the $name parameter. Hopefully, this can be fixed
          in the future.

          Note: If you want different permissions than root:root 640, you
          will need to create a 'file' object to manage the target file."

  ensurable

  newparam(:name) do
    isnamevar
    desc "A variable of the format 'path:username'. This will hopefully be
          split in the future but, for now, you cannot use usernames that
          contain a colon ':'."

    validate do |value|
      target = value.split(':').first

      raise Puppet::Error, "name is missing either the path or the username. Name format must be 'path:username'" unless %r{.+:.+}.match?(value)

      raise Puppet::Error, "File paths must be fully qualified, not #{target}" unless %r{^/}.match?(value)
    end
  end

  newproperty(:password) do
    desc "The user's password, as plain text or as a ready-made hash.

          Plain text is stored as a SHA-512 crypt hash with a random salt. It
          is checked against the stored hash, so the entry is only rewritten
          when the password changes or the stored hash is SHA-1 or MD5.

          These ready-made hashes are stored as given:

          * SHA-256 crypt (`$5$`) and SHA-512 crypt (`$6$`)
          * bcrypt (`$2y$`)
          * yescrypt (`$y$`), on EL9 and later
          * unsalted SHA-1 (`{SHA}`), which is deprecated and will be removed
            in the next major release

          MD5 hashes (`$1$` and `$apr1$`), and hashes that the host's crypt
          library cannot check, are an error."

    # The plain text is compared with the stored hash, so it must never reach
    # logs or reports.
    sensitive true

    def insync?(is)
      return is == should if hashed?

      strong_hash?(is) && crypt(should, is) == is
    end

    def sync
      provider.passwd_sync
    end

    def retrieve
      provider.passwd_retrieve
    end

    # Raise an error if the value is a hash that must not, or cannot, be used,
    # and warn if it is deprecated.
    def check_hash
      if sha1?
        Puppet.puppet_deprecation_warning(
          "#{resource.ref}: '{SHA}' password hashes are unsalted SHA-1 and are deprecated. " \
          'Support for them will be removed in the next major release. Use a SHA-512 crypt hash or the plain text password.',
          key: "#{resource.ref} {SHA}", file: resource.file, line: resource.line,
        )
      elsif md5?(should)
        raise Puppet::Error, 'MD5 password hashes are not supported. Use a SHA-512 crypt hash or the plain text password.'
      elsif hashed? && !usable?
        raise Puppet::Error, "The password hash is malformed, or this host's crypt library does not support it."
      end
    end

    # @return [String] the hash to store for this password
    def to_stored_hash
      check_hash
      return should if hashed?

      require 'securerandom'
      hash = crypt(should, "$6$#{SecureRandom.alphanumeric(16)}")
      raise Puppet::Error, "This host's crypt library could not create a SHA-512 hash of the password." unless hash&.start_with?('$6$')

      hash
    end

    private

    def sha1?
      should.start_with?('{SHA}')
    end

    def md5?(value)
      value.start_with?('$1$', '$apr1$')
    end

    def strong_hash?(value)
      value.is_a?(String) && value.match?(%r{\A\$(5|6|2[abxy]|y|gy)\$})
    end

    def hashed?
      sha1? || md5?(should) || strong_hash?(should)
    end

    # A well-formed hash, used as the salt, gives a hash of the same scheme and
    # length. crypt returns nothing, an error token or a different length for
    # one that is malformed or not supported.
    def usable?
      result = crypt('', should)

      strong_hash?(result) && result.length == should.length
    end

    def crypt(password, salt)
      password.crypt(salt)
    rescue SystemCallError, ArgumentError
      nil
    end
  end

  # @return [String] the path of the file that holds the entry
  def target
    self[:name].split(':').first
  end

  # @return [Boolean] whether the catalog has a file resource for the target
  def target_in_catalog?
    return false unless catalog

    catalog.resources.any? { |r| r.is_a?(Puppet::Type.type(:file)) && (r[:name] == target) }
  end

  # Check the hash here, not when the resource is created, so that a bad one
  # fails only its own entry, and --noop reports it.
  def retrieve
    parameter(:password).check_hash unless self[:ensure] == :absent

    super
  end

  autorequire(:file) do
    err "You must declare a 'file' object to manage #{target}!" unless target_in_catalog?

    target
  end

  validate do
    required_fields = [ :password ]

    required_fields.each do |req|
      unless @parameters.include?(req)
        raise Puppet::Error, "You must specify #{req}."
      end
    end
  end
end
