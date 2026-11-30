[![License](https://img.shields.io/:license-apache-blue.svg)](http://www.apache.org/licenses/LICENSE-2.0.html)
[![CII Best Practices](https://bestpractices.coreinfrastructure.org/projects/73/badge)](https://bestpractices.coreinfrastructure.org/projects/73)
[![Puppet Forge](https://img.shields.io/puppetforge/v/simp/simp_apache.svg)](https://forge.puppetlabs.com/simp/simp_apache)
[![Puppet Forge Downloads](https://img.shields.io/puppetforge/dt/simp/simp_apache.svg)](https://forge.puppetlabs.com/simp/simp_apache)
[![Build Status](https://travis-ci.org/simp/pupmod-simp-simp_apache.svg)](https://travis-ci.org/simp/pupmod-simp-simp_apache)

## Reference

See the [Reference Documentation](./REFERENCE.md) for full details

## Turning `simp_apache::conf::syslog` off with simp/rsyslog 11

simp/rsyslog 11 only purges `/etc/rsyslog.simp.d` when
`rsyslog::config::purge_rule_dir` is `true`, which the `simp:defaults` profile
sets. Without the purge, setting `simp_apache::conf::syslog` back to `false`
leaves the rules this module wrote (`99_simp_local/XX_apache_error.conf`,
`99_simp_local/YY_apache_access.conf`) in place, and rsyslog keeps writing
Apache messages to the Apache log files.

To remove them, declare them absent in Hiera:

```yaml
rsyslog::rules:
  '99_simp_local/XX_apache_error.conf':
    ensure: absent
  '99_simp_local/YY_apache_access.conf':
    ensure: absent
```

This only takes effect on nodes where the `rsyslog` class is still in the
catalog, for example through `simp_rsyslog`. Elsewhere, delete the file by
hand. rsyslog reads the change at its next restart, unless
`rsyslog::restart_on_change` or the rsyslog service parameters are set.

## This is a SIMP module

This module is a component of the [System Integrity Management Platform](https://simp-project.com),
a compliance-management framework built on Puppet.

If you find any issues, they can be submitted to our [JIRA](https://simp-project.atlassian.net/).

Please read our [Contribution Guide](https://simp.readthedocs.io/en/stable/contributors_guide/index.html).
