# This class sets up apache.conf.
#
# @param httpd_timeout
#   The Timeout variable. Renamed to not conflict with the Puppet
#   reserved word 'timeout'.
#
# @param httpd_loglevel
#   The LogLevel variable. Renamed to not conflict with the Puppet
#   reserved word 'loglevel'.
#
# @param listen
#   An array of ports upon which Apache should listen.
#
#   NOTE: If you are using an IPv6 with a port, you need to
#     bracket the address
#
# @param firewall
#   Whether or not to use the SIMP IPTables module.
#
# @param syslog
#   Whether or not to use the SIMP Rsyslog module.
#
# @param syslog_target
#   If $syslog is true, store the apache logs at this
#   location.
#
# @param purge
#   Whether or not to purge the configuration directories.
#
# The `prefork_*`, `worker_*` and `event_*` parameters only take effect on
# hosts that load that MPM; EL8 and later load `event` by default. A
# `ServerLimit` or `ThreadLimit` that is set lower than the other settings of
# its MPM need is kept, with a compile warning, and Apache lowers those
# settings to fit.
#
# @param prefork_startservers
#   `StartServers` for the `prefork` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param prefork_minspareservers
#   `MinSpareServers` for the `prefork` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param prefork_maxspareservers
#   `MaxSpareServers` for the `prefork` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param prefork_serverlimit
#   `ServerLimit` for the `prefork` MPM. Not written when unset, so the Apache default
#   applies.
#   When unset and `prefork_maxclients` is more than 256, it is set to
#   `prefork_maxclients`.
#
# @param prefork_maxclients
#   `MaxClients` for the `prefork` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param prefork_maxrequestsperchild
#   `MaxRequestsPerChild` for the `prefork` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param worker_startservers
#   `StartServers` for the `worker` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param worker_maxclients
#   `MaxClients` for the `worker` MPM. Not written when unset, so the Apache default
#   applies.
#   `ServerLimit` is set to the number of servers this needs, when that is more
#   than 16.
#
# @param worker_minsparethreads
#   `MinSpareThreads` for the `worker` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param worker_maxsparethreads
#   `MaxSpareThreads` for the `worker` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param worker_threadsperchild
#   `ThreadsPerChild` for the `worker` MPM. Not written when unset, so the Apache default
#   applies.
#   `ThreadLimit` is set to this value, when it is more than 64.
#
# @param worker_maxrequestsperchild
#   `MaxRequestsPerChild` for the `worker` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param event_startservers
#   `StartServers` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param event_serverlimit
#   `ServerLimit` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#   When unset and `event_maxrequestworkers` needs more than 16 servers, it is
#   set to the number needed.
#
# @param event_threadlimit
#   `ThreadLimit` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#   When unset and `event_threadsperchild` is more than 64, it is set to
#   `event_threadsperchild`.
#
# @param event_threadsperchild
#   `ThreadsPerChild` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param event_maxrequestworkers
#   `MaxRequestWorkers` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param event_minsparethreads
#   `MinSpareThreads` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param event_maxsparethreads
#   `MaxSpareThreads` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#
# @param event_maxconnectionsperchild
#   `MaxConnectionsPerChild` for the `event` MPM. Not written when unset, so the Apache default
#   applies.
#
# @see The following parameters are referenced in the stock apache
#   documentation
#
# @param keepalive
# @param maxkeepalive
# @param keepalivetimeout
# @param includes
# @param serveradmin
# @param servername
# @param allowroot
# @param defaulttype
# @param enablemmap
# @param enablesendfile
# @param user
# @param group
# @param logformat
# @param logfacility
#
# @author https://github.com/simp/pupmod-simp-simp_apache/graphs/contributors
#
class simp_apache::conf (
  Integer                                            $httpd_timeout                = 120,
  Boolean                                            $keepalive                    = false,
  Integer                                            $maxkeepalive                 = 100,
  Integer                                            $keepalivetimeout             = 15,
  Optional[Integer]                                  $prefork_startservers         = undef,
  Optional[Integer]                                  $prefork_minspareservers      = undef,
  Optional[Integer]                                  $prefork_maxspareservers      = undef,
  Optional[Integer]                                  $prefork_serverlimit          = undef,
  Optional[Integer]                                  $prefork_maxclients           = undef,
  Optional[Integer]                                  $prefork_maxrequestsperchild  = undef,
  Optional[Integer]                                  $worker_startservers          = undef,
  Optional[Integer]                                  $worker_maxclients            = undef,
  Optional[Integer]                                  $worker_minsparethreads       = undef,
  Optional[Integer]                                  $worker_maxsparethreads       = undef,
  Optional[Integer]                                  $worker_threadsperchild       = undef,
  Optional[Integer]                                  $worker_maxrequestsperchild   = undef,
  Optional[Integer[1]]                               $event_startservers           = undef,
  Optional[Integer[1]]                               $event_serverlimit            = undef,
  Optional[Integer[1]]                               $event_threadlimit            = undef,
  Optional[Integer[1]]                               $event_threadsperchild        = undef,
  Optional[Integer[1]]                               $event_maxrequestworkers      = undef,
  Optional[Integer[1]]                               $event_minsparethreads        = undef,
  Optional[Integer[1]]                               $event_maxsparethreads        = undef,
  Optional[Integer[0]]                               $event_maxconnectionsperchild = undef,
  Array[Variant[Simplib::Host::Port, Simplib::Port]] $listen                       = [80],
  Optional[Array[String]]                            $includes                     = undef,
  String                                             $serveradmin                  = 'root@localhost',
  Optional[String]                                   $servername                   = undef,
  Simplib::Netlist                                   $allowroot                    = ['127.0.0.1','::1'],
  String                                             $defaulttype                  = 'text/plain',
  Boolean                                            $enablemmap                   = true,
  Boolean                                            $enablesendfile               = true,
  String                                             $user                         = 'apache',
  String                                             $group                        = 'apache',
  Simp_apache::LogSeverity                           $httpd_loglevel               = 'warn',
  String                                             $logformat                    = '%h %l %u %t \"%r\" %>s %b \"%{Referer}i\" \"%{User-Agent}i\"',
  Simplib::Syslog::LowerFacility                     $logfacility                  = 'local6',
  Boolean                                            $firewall                     = simplib::lookup('simp_options::firewall', { 'default_value' => false }),
  Boolean                                            $syslog                       = simplib::lookup('simp_options::syslog', { 'default_value' => false }),
  Stdlib::AbsolutePath                               $syslog_target                = '/var/log/httpd',
  Boolean                                            $purge                        = true
) {
  include 'simp_apache'

  $_prefork_settings = simp_apache::mpm_settings('prefork', {
      'ServerLimit'         => $prefork_serverlimit,
      'StartServers'        => $prefork_startservers,
      'MinSpareServers'     => $prefork_minspareservers,
      'MaxSpareServers'     => $prefork_maxspareservers,
      'MaxClients'          => $prefork_maxclients,
      'MaxRequestsPerChild' => $prefork_maxrequestsperchild,
  })

  $_worker_settings = simp_apache::mpm_settings('worker', {
      'StartServers'        => $worker_startservers,
      'ThreadsPerChild'     => $worker_threadsperchild,
      'MaxClients'          => $worker_maxclients,
      'MinSpareThreads'     => $worker_minsparethreads,
      'MaxSpareThreads'     => $worker_maxsparethreads,
      'MaxRequestsPerChild' => $worker_maxrequestsperchild,
  })

  $_event_settings = simp_apache::mpm_settings('event', {
      'ServerLimit'            => $event_serverlimit,
      'ThreadLimit'            => $event_threadlimit,
      'StartServers'           => $event_startservers,
      'ThreadsPerChild'        => $event_threadsperchild,
      'MaxRequestWorkers'      => $event_maxrequestworkers,
      'MinSpareThreads'        => $event_minsparethreads,
      'MaxSpareThreads'        => $event_maxsparethreads,
      'MaxConnectionsPerChild' => $event_maxconnectionsperchild,
  })

  # Make sure the networks are all formatted correctly for Apache.
  $l_allowroot = simp_apache::munge_httpd_networks($allowroot)

  file { [
      '/etc/httpd/conf',
      '/etc/httpd/conf.d'
    ]:
      ensure   => 'directory',
      owner    => 'root',
      group    => $group,
      mode     => '0640',
      recurse  => true,
      purge    => $purge,
      force    => $purge,
      checksum => undef
  }

  file { '/etc/httpd/conf/httpd.conf':
    ensure  => 'file',
    owner   => 'root',
    group   => $group,
    mode    => '0640',
    content => template("${module_name}/etc/httpd/conf/httpd.conf.erb")
  }

  $_modules_target = $facts['os']['hardware'] ? {
    'x86_64' => '/usr/lib64/httpd/modules',
    default  => '/usr/lib/httpd/modules'
  }

  file { $simp_apache::data_dir:
    ensure => 'directory',
    owner  => 'root',
    group  => 'apache',
    mode   => '0640'
  }

  file { '/etc/httpd/conf/magic':
    ensure  => 'file',
    owner   => 'root',
    group   => 'apache',
    mode    => '0640',
    replace => false,
    content => epp("${module_name}/etc/httpd/conf/magic.epp")
  }

  file { '/etc/httpd/conf.d/welcome.conf': ensure => 'absent' }

  file { '/etc/mime.types':
    owner => 'root',
    group => 'root',
    mode  => '0644'
  }

  file { '/etc/httpd/logs':
    ensure => 'symlink',
    target => '/var/log/httpd',
    force  => true
  }

  file { '/etc/httpd/modules':
    ensure => 'symlink',
    target => $_modules_target,
    force  => true
  }

  file { '/etc/httpd/run':
    ensure => 'symlink',
    target => '/var/run/httpd',
    force  => true
  }

  file { '/var/log/httpd':
    ensure => 'directory',
    owner  => 'root',
    group  => 'root',
    mode   => '0700'
  }

  file { 'httpd_modules':
    ensure => 'directory',
    path   => $_modules_target,
    owner  => 'root',
    group  => 'root',
    mode   => '0755'
  }

  if $firewall {
    include 'iptables'

    iptables::listen::tcp_stateful { 'allow_http':
      order        => 11,
      trusted_nets => $l_allowroot,
      dports       => $listen
    }
  }

  if $syslog {
    include 'rsyslog'
    rsyslog::rule::local { 'XX_apache_error':
      rule            => '$programname == \'httpd\' and $syslogseverity-text == \'err\'',
      target_log_file => "${syslog_target}/error_log",
      stop_processing => true
    }
    rsyslog::rule::local { 'YY_apache_access':
      rule            => '$programname == \'httpd\'',
      target_log_file => "${syslog_target}/access_log",
      stop_processing => true
    }
  }
}
