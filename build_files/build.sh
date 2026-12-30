#!/bin/bash
set -ouex pipefail

# Enable code signing
dnf5 -y install dnf5-plugins
dnf5 -y copr enable ublue-os/packages
dnf5 -y install /tmp/akmods-common/ublue-os/ublue-os-akmods-addons*.rpm
dnf5 -y install ublue-os-signing
cp /usr/etc/containers/policy.json /etc/containers/policy.json
rm -rf /usr/etc

# Install utilities
dnf5 -y install \
  docker-compose \
  firewalld \
  nfs-utils \
  nut \
  restic \
  smartmontools \
  tailscale

# Install Rex
dnf5 config-manager addrepo --from-repofile=https://pkgs.superlogical.com/rex/rex.repo
dnf5 -y install --from-repo=rex rex

# Install ZFS
dnf5 -y install /tmp/akmods-zfs/kmods/zfs/*.rpm
dnf5 -y install /tmp/akmods-zfs/kmods/zfs/other/zfs-dracut-*.rpm
while IFS= read -r kernel; do
  depmod -a "$kernel"
  if ! vermagic=$(modinfo -k "$kernel" -F vermagic zfs); then
    echo "Cannot find ZFS module for kernel $kernel" >&2
    exit 1
  fi
  if [[ ${vermagic%% *} != "$kernel" ]]; then
    echo "ZFS module mismatch: expected $kernel, got $vermagic" >&2
    exit 1
  fi
done <<< "$(rpm -q kernel-core --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}\n')"
echo "zfs" > /etc/modules-load.d/zfs.conf

# Setup services
systemctl enable rpm-ostreed-automatic.timer
systemctl disable zincati.service

# Copy system files
cp -af /ctx/system_files/. /

# Clean up
dnf5 clean all
rm -rf \
  /run/dnf \
  /run/nut \
  /run/selinux-policy \
  /var/lib/dnf \
  /var/lib/tailscale
