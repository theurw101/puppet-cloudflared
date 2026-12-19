# @summary Install cloudflared package
class cloudflared::install {
  # Resolve 'latest' to a real release via the cloudflared fact, so a new release gets a new
  # file name and is downloaded. Without the fact (fresh node) fall back to GitHub's latest URL;
  # if GitHub was unreachable when facts ran, keep the installed version.
  $target_version = $cloudflared::version ? {
    'latest' => [$facts.dig('cloudflared', 'latest'), $facts.dig('cloudflared', 'installed'), 'latest'].filter |$v| { $v =~ NotUndef }[0],
    default  => $cloudflared::version,
  }
  $package_url = $target_version ? {
    'latest' => 'https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux',
    default  => "https://github.com/cloudflare/cloudflared/releases/download/${target_version}/cloudflared-linux",
  }
  # os.architecture is amd64/arm64 on Debian and x86_64/aarch64 on RedHat/Suse
  $arch = $facts['os']['architecture'] ? {
    /^(x86_64|amd64)$/  => 'x86_64',
    /^(aarch64|arm64)$/ => 'aarch64',
    default             => undef,
  }
  if $cloudflared::package_ensure == 'present' {
    if $arch == undef {
      fail("cloudflared: architecture ${facts['os']['architecture']} is not supported (supported: x86_64/amd64, aarch64/arm64)")
    }
    case $facts['os']['family'] {
      'Debian': {
        $deb_arch = $arch ? {
          'x86_64'  => 'amd64',
          'aarch64' => 'arm64',
        }
        $package_file = "/tmp/cloudflared-${target_version}.deb"
        archive { $package_file:
          source => "${package_url}-${deb_arch}.deb",
        }
        # 'latest' with a local source means "the version in package_file"; dpkg -i also downgrades
        package { 'cloudflared':
          ensure   => latest, # lint:ignore:package_ensure
          provider => 'dpkg',
          source   => $package_file,
          require  => Archive[$package_file],
        }
      }
      'RedHat', 'Suse': {
        $package_file = "/tmp/cloudflared-${target_version}.rpm"
        archive { $package_file:
          source => "${package_url}-${arch}.rpm",
        }
        # the rpm provider updates with `rpm -U --oldpackage`, so downgrades work too
        package { 'cloudflared':
          ensure   => latest, # lint:ignore:package_ensure
          provider => 'rpm',
          source   => $package_file,
          require  => Archive[$package_file],
        }
      }
      default: {
        fail("${facts['os']['family']} not supported")
      }
    }
    file { '/etc/cloudflared':
      ensure  => directory,
      owner   => 'root',
      group   => 'root',
      mode    => '0755',
      require => Package['cloudflared'],
    }
    exec { 'install_cloudflared_service':
      command => '/usr/bin/cloudflared service install',
      creates => '/etc/systemd/system/cloudflared.service',
      require => File['/etc/cloudflared'],
      notify  => Service['cloudflared'],
    }
  } elsif $cloudflared::package_ensure == 'absent' {
    exec { 'uninstall_cloudflared_service':
      command => '/usr/bin/cloudflared service uninstall',
      onlyif  => '/usr/bin/test -f /etc/systemd/system/cloudflared.service',
      path    => ['/usr/bin', '/bin'],
    }
    package { 'cloudflared':
      ensure  => absent,
      require => Exec['uninstall_cloudflared_service'],
    }
  }
}
