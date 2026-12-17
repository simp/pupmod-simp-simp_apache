# @summary Return the directives to write for one MPM, with the limits they need
#
# Apache lowers `MaxClients`/`MaxRequestWorkers` to what `ServerLimit` allows,
# and `ThreadsPerChild` to `ThreadLimit`, and only logs a warning. So when a
# limit is not set and the other settings need more than Apache's default, it
# is added. A limit that is set too low is kept, with a compile warning.
#
# @api private
#
# @param mpm
#   The MPM the settings are for
#
# @param settings
#   Directive names mapped to their values; `undef` values are not written.
#   `ServerLimit` and `ThreadLimit`, when present, come first.
#
# @return [Hash[String, Integer]]
#   The directives to write, in order
#
function simp_apache::mpm_settings(
  Enum['prefork', 'worker', 'event'] $mpm,
  Hash[String, Optional[Integer]]    $settings,
) >> Hash[String, Integer] {
  $_set = $settings.filter |$_directive, $value| { $value =~ NotUndef }

  if $mpm == 'prefork' {
    $_needed = { 'ServerLimit' => [$_set['MaxClients'], 256] }
  }
  else {
    # Apache's defaults for ThreadsPerChild, ThreadLimit and ServerLimit
    $_threads = max(pick($_set['ThreadsPerChild'], 25), 1)
    $_workers = $mpm ? { 'worker' => $_set['MaxClients'], default => $_set['MaxRequestWorkers'] }
    $_servers = $_workers ? { undef => undef, default => ($_workers + $_threads - 1) / $_threads }

    $_needed = {
      'ThreadLimit' => [$_set['ThreadsPerChild'], 64],
      'ServerLimit' => [$_servers, 16],
    }
  }

  $_limits = $_needed.reduce({}) |$memo, $entry| {
    [$need, $default] = $entry[1]

    if $need =~ Undef {
      $memo
    }
    elsif $_set[$entry[0]] =~ NotUndef {
      if $_set[$entry[0]] < $need {
        warning("simp_apache::conf: the ${mpm} MPM's ${entry[0]} of ${_set[$entry[0]]} is too low for its other settings, which need ${need}; Apache will lower them to fit")
      }
      $memo
    }
    elsif $need > $default {
      $memo + { $entry[0] => $need }
    }
    else {
      $memo
    }
  }

  $_limits + $_set
}
