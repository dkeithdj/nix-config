# My Nix-Config

## Structure

- `flake.nix` - Entrypoint for hosts and user home configurations
- `hosts` - NixOS configurations accessible via `sudo nixos-rebuild switch --flake .#<host>`.
  - `common` - Shared configurations consumed by the machine specific ones.
    - `core` - Configurations present across all hosts. This is a hard rule! If something isn't core, it is optional.
    - `disks` - Declarative disk partition and format specifications via disko.
    - `optional` - Optional configurations present across more than one host.
    - `users` - Host level user configurations present across at least one host.
  - `altair` - Destop PC (not fully configured yet)
  - `canopus` - HP Laptop
  - `polaris` - Qemu VM Sandbox
- `home/<user>` - Home-manager configurations, built automatically during host rebuilds.
  - `common` - shared home-manager configurations consumed the user's machine specific ones.
    - `core` - Home-manager configurations present for user across all machines. This is a hard rule! If something isn't core, it is optional.
    - `optional` - Optional home-manager configurations that can be added for specific machines.
      The home-manager core and options are defined in host-specific .nix files housed in `home/<user>`.
- `lib` - Custom library used throughout the nix-config to make import paths more readable.
- `modules` - Custom modules to enable special functionality for nixos or home-manager oriented configurations.
- `nixos-installer` - A stripped down version of the main nix-config flake used exclusively for generating ISOs and during installation of NixOS and nix-config on hosts.
- `overlays` - Custom modifications to upstream packages.
- `pkgs` - Custom packages meant to be shared or upstreamed.
- `vars` - Custom variables used throughout the nix-config. Most of the variables are focused on the primary user across all hosts.
- `scripts` - Custom scripts for automation, including remote installation and bootstrapping of NixOS and nix-config.

## Secrets Management

Secrets for this config are stored in a private repository called nix-secrets that is pulled in as a flake input and managed using the sops-nix tool.

## Kanata on macOS (deneb)

Every `darwin-rebuild switch` upgrades kanata to the latest Homebrew version, signs it with a persistent local certificate and runs it from `/usr/local/libexec/kanata`. The Karabiner driver and the macOS permissions have to be set up by hand. See `hosts/common/optional/kanata/deneb.nix`.

### 1. Install the Karabiner driver

Do this on a new machine, and again when a kanata release needs a different driver version.

| kanata             | driver   |
| ------------------ | -------- |
| 1.13.0             | `v8.0.0` |
| older than 1.13.0  | `v6.2.0` |

For newer releases, look up the version in [kanata's macOS setup guide](https://github.com/jtroo/kanata/blob/main/docs/setup-macos.md). Use the version it names, not simply the newest driver.

```sh
VERSION=8.0.0
curl -fL -o "/tmp/karabiner-driver-$VERSION.pkg" "https://github.com/pqrs-org/Karabiner-DriverKit-VirtualHIDDevice/releases/download/v$VERSION/Karabiner-DriverKit-VirtualHIDDevice-$VERSION.pkg"
sudo installer -pkg "/tmp/karabiner-driver-$VERSION.pkg" -target /
sudo /Applications/.Karabiner-VirtualHIDDevice-Manager.app/Contents/MacOS/Karabiner-VirtualHIDDevice-Manager forceActivate
```

If macOS asks, approve the driver in System Settings > General > Login Items & Extensions > Driver Extensions. Then reboot.

Karabiner-Elements bundles its own copy of this driver, so installing or updating it can replace the version kanata needs.

### 2. Grant permissions

Needed once per machine. In System Settings > Privacy & Security, add `/usr/local/libexec/kanata` (click +, then Cmd+Shift+G to type the path) and turn it on under both:

- Input Monitoring
- Accessibility

Remove any older kanata entries, such as ones pointing to `/opt/homebrew`. The grants are tied to the certificate in `/var/lib/kanata-signing`, so they should survive kanata updates. If that directory is deleted, grant them again.

### Troubleshooting

Check the logs first: `tail /var/log/kanata.out.log /var/log/kanata.err.log`

- `connect_failed asio.system:2`: the driver version doesn't match kanata, or its daemon isn't running. Check `/usr/local/libexec/kanata --version` and redo step 1.
- `needs macOS Input Monitoring permission` or `needs macOS Accessibility permission`: redo step 2.
- Restart kanata: `sudo launchctl kickstart -k system/org.nixos.kanata`

## Heavily inspired by these awesome people

- [EmergentMind](https://github.com/EmergentMind)
- [Misterio77](https://github.com/Misterio77)
- [Aylur](https://github.com/Aylur)
