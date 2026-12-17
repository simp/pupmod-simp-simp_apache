# @summary Configures an Apache server with SSL support
#
# Ensures that the appropriate files are in the appropriate places and have the
# correct permissions.
#
# @NOTE: Any parameter that comes directly from Apache is not documented
# here and should be found in the Apache mod_ssl reference
# documentation.
#
# @param listen
#   An array of ports upon which the stock SSL configuration should
#   listen.
#
#   @NOTE: If you are using an IPv6 with a port, you need to bracket the
#   address
#
# @param trusted_nets
#   An array of networks that you trust to connect to your server.
#
# @param logformat
#   The default LogFormat to be used for SSL logging. Set to '' to
#   disable logging.
#
# @param enable_default_vhost
#   Whether to activate the default VirtualHost on the $listen port.
#
# @param firewall
#   Whether to use the SIMP iptables module.
#
# @param pki
#   * If 'simp', include SIMP's pki module and use pki::copy to manage
#     application certs in /etc/pki/simp_apps/simp_apache/x509
#   * If true, do *not* include SIMP's pki module, but still use pki::copy
#     to manage certs in /etc/pki/simp_apps/simp_apache/x509
#   * If false, do not include SIMP's pki module and do not use pki::copy
#     to manage certs.  You will need to appropriately assign a subset of:
#     * app_pki_dir
#     * app_pki_key
#     * app_pki_cert
#     * app_pki_ca
#     * app_pki_ca_dir
#
# @param app_pki_external_source
#   * If pki = 'simp' or true, this is the directory from which certs will be
#     copied, via pki::copy.  Defaults to /etc/pki/simp/x509.
#
#   * If pki = false, this variable has no effect.
#
# @param app_pki_dir
#   This variable controls the basepath of $app_pki_key, $app_pki_cert,
#   $app_pki_ca, $app_pki_ca_dir, and $app_pki_crl.
#   It defaults to /etc/pki/simp_apps/simp_apache/pki.
#
# @param app_pki_key
#   Path and name of the private SSL key file
#
# @param app_pki_cert
#   Path and name of the public SSL certificate
#
# @param app_pki_ca_dir
#   Path to the CA.
#
# @param haveged
#   Deprecated. Whether to use the SIMP haveged module to assist with entropy
#   generation.
#
#   `simp/haveged` is an optional dependency and must be installed
#   separately. This parameter will be removed in the next major release;
#   use `rngd` instead.
#
# @param rngd
#   Whether to include the `rngd` class to assist with entropy generation.
#
#   By default `rngd` only installs `rng-tools`; set `rngd::service_ensure`
#   and `rngd::service_enable` to manage the service.
#
# @see https://httpd.apache.org/docs/current/mod/mod_ssl.html#sslverifyclient
#
# @param openssl_cipher_suite
#   The Cipher Suite the client is permitted to negotiate in the SSL handshake
#   phase for TLS 1.2 and earlier. It has no effect on TLS 1.3; see
#   `tls13_cipher_suites`.
#
# @param tls13_cipher_suites
#   The TLS 1.3 cipher suites the client is permitted to negotiate, written as
#   `SSLCipherSuite TLSv1.3 <suites>`. For example:
#   `['TLS_AES_256_GCM_SHA384', 'TLS_AES_128_GCM_SHA256']`.
#
#   When unset, the directive is not written and OpenSSL's TLS 1.3 suites
#   apply, which on EL come from the system crypto policy.
#
#   It is written in the default VirtualHost, so it has no effect when
#   `enable_default_vhost` is `false` or `ssl_protocols` does not enable TLS
#   1.3. A compile warning says so.
#
# @param ssl_protocols
#   This directive can be used to control which versions of the SSL/TLS
#   protocol will be accepted in new connections. Entries that do not start
#   with `+`, `-` or `all` are written with a `+` prefix.
#
#   TLS 1.3 does not support renegotiation, so `SSLVerifyClient` set in a
#   `<Directory>` or `<Location>` block needs a client that supports
#   post-handshake authentication. Set `['TLSv1.2']` to turn off TLS 1.3.
#
# @param ssl_honor_cipher_order
#   Option to prefer the server's cipher preference order.
#
# @param sslverifyclient
#   This directive sets the Certificate verification level for the Client
#   Authentication.
#
# @param sslverifydepth
#   This directive sets how deeply mod_ssl should verify before deciding that
#   the clients don't have a valid certificate.
#
# @author https://github.com/simp/pupmod-simp-simp_apache/graphs/contributors
#
class simp_apache::ssl (
  Array[Variant[Simplib::Host::Port, Simplib::Port]] $listen                  = [443],
  Simplib::Netlist                                   $trusted_nets            = simplib::lookup('simp_options::trusted_nets', { 'default_value' => ['127.0.0.1', '::1'] }),
  Array[String]                                      $openssl_cipher_suite    = simplib::lookup('simp_options::openssl::cipher_suite', { 'default_value' => ['DEFAULT', '!MEDIUM'] }),
  Optional[Array[String[1], 1]]                      $tls13_cipher_suites     = undef,
  Array[String]                                      $ssl_protocols           = ['TLSv1.2', 'TLSv1.3'],
  Boolean                                            $ssl_honor_cipher_order  = true,
  String                                             $sslverifyclient         = 'require',
  Integer                                            $sslverifydepth          = 10,
  Variant[Boolean,Enum['simp']]                      $pki                     = simplib::lookup('simp_options::pki', { 'default_value' => false }),
  String                                             $app_pki_external_source = simplib::lookup('simp_options::pki::source', { 'default_value' => '/etc/pki/simp/x509' }),
  Stdlib::AbsolutePath                               $app_pki_dir             = '/etc/pki/simp_apps/simp_apache/x509',
  Stdlib::AbsolutePath                               $app_pki_ca_dir          = "${app_pki_dir}/cacerts",
  Stdlib::AbsolutePath                               $app_pki_cert            = "${app_pki_dir}/public/${facts['networking']['fqdn']}.pub",
  Stdlib::AbsolutePath                               $app_pki_key             = "${app_pki_dir}/private/${facts['networking']['fqdn']}.pem",
  String                                             $logformat               = '%t %h %{SSL_CLIENT_S_DN_CN}x %{SSL_PROTOCOL}x %{SSL_CIPHER}x \"%r\" %b %s',
  Boolean                                            $enable_default_vhost    = true,
  Boolean                                            $firewall                = simplib::lookup('simp_options::firewall', { 'default_value' => false, }),
  Boolean                                            $haveged                 = simplib::lookup('simp_options::haveged', { 'default_value' => false }),
  Boolean                                            $rngd                    = false
) {
  include 'simp_apache'

  if $haveged {
    deprecation('simp_apache::ssl::haveged', "${module_name}: 'simp_apache::ssl::haveged' (and 'simp_options::haveged') is deprecated and will be removed in the next major release. Use 'simp_apache::ssl::rngd' instead.", false)
    simplib::assert_optional_dependency($module_name, 'simp/haveged')
    include 'haveged'
  }

  if $rngd { include 'rngd' }

  if $tls13_cipher_suites {
    # Apply the SSLProtocol entries in order, as mod_ssl does, to find out
    # whether TLS 1.3 ends up enabled.
    $_tls13_enabled = $ssl_protocols.reduce(false) |$enabled, $entry| {
      $_entry = downcase($entry)
      if $_entry =~ /^\+?(all|tlsv1\.3)$/ { true }
      elsif $_entry =~ /^-(all|tlsv1\.3)$/ { false }
      else { $enabled }
    }

    if !$enable_default_vhost {
      warning("${module_name}: 'simp_apache::ssl::tls13_cipher_suites' has no effect because 'enable_default_vhost' is false")
    }
    elsif !$_tls13_enabled {
      warning("${module_name}: 'simp_apache::ssl::tls13_cipher_suites' has no effect because 'ssl_protocols' does not enable TLSv1.3")
    }
  }

  file { '/etc/httpd/conf.d/ssl.conf':
    ensure  => 'file',
    owner   => pick($simp_apache::conf::user,'root'),
    group   => pick($simp_apache::conf::group,'apache'),
    mode    => '0640',
    content => template("${module_name}/etc/httpd/conf.d/ssl.conf.erb"),
    notify  => Class['simp_apache::service']
  }

  if $firewall {
    include 'iptables'

    iptables::listen::tcp_stateful { 'allow_https':
      order        => 11,
      trusted_nets => $trusted_nets,
      dports       => $listen
    }
  }

  if $pki {
    pki::copy { 'simp_apache':
      source => $app_pki_external_source,
      group  => pick($simp_apache::conf::group,'apache'),
      pki    => $pki,
      notify => Class['simp_apache::service']
    }
  }
}
