#
# Return the version of apache installed on the system.
#
# Runs `httpd -v` directly. `apachectl -v` only passes `-v` through to
# `httpd`, and on EL the `apachectl` wrapper is only meant for starting,
# stopping and restarting the service.
#
# Returns 'unknown' if the version cannot be determined.
#
Facter.add('apache_version') do
  httpd = Facter::Core::Execution.which('httpd')
  confine { httpd }

  setcode do
    output = Facter::Core::Execution.execute("#{httpd} -v", on_fail: nil)
    version = output.to_s.split("\n").first.to_s[%r{Apache/(\d+(?:\.\d+)*)}, 1]
    version || 'unknown'
  end
end
