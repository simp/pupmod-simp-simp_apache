[![License](https://img.shields.io/:license-apache-blue.svg)](http://www.apache.org/licenses/LICENSE-2.0.html)
[![CII Best Practices](https://bestpractices.coreinfrastructure.org/projects/73/badge)](https://bestpractices.coreinfrastructure.org/projects/73)
[![Puppet Forge](https://img.shields.io/puppetforge/v/simp/simp_apache.svg)](https://forge.puppetlabs.com/simp/simp_apache)
[![Puppet Forge Downloads](https://img.shields.io/puppetforge/dt/simp/simp_apache.svg)](https://forge.puppetlabs.com/simp/simp_apache)
[![Build Status](https://travis-ci.org/simp/pupmod-simp-simp_apache.svg)](https://travis-ci.org/simp/pupmod-simp-simp_apache)

## Reference

See the [Reference Documentation](./REFERENCE.md) for full details

## Breaking changes in 10.0.0

An `htaccess` entry now fails when its `password` is one of these:

* an MD5 hash (`$1$` or `$apr1$`)
* a hash that is malformed, or that the host's crypt library does not support

Earlier releases treated these as plain text, so the password they were made
from never worked. Use a SHA-512 crypt hash, which `htpasswd -n5 <user>` prints,
or the plain text password.

## This is a SIMP module

This module is a component of the [System Integrity Management Platform](https://simp-project.com),
a compliance-management framework built on Puppet.

If you find any issues, they can be submitted to our [JIRA](https://simp-project.atlassian.net/).

Please read our [Contribution Guide](https://simp.readthedocs.io/en/stable/contributors_guide/index.html).
