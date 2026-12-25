{
  lib,
  pkgs,
  ...
}:
let
  # macOS ties Input Monitoring / Accessibility grants to a binary's code
  # signature. Homebrew's kanata is only ad-hoc signed, so every update looks
  # like a new program and loses its grant. Run a copy signed with our own
  # persistent certificate instead, so its identity survives updates.
  kanataBin = "/usr/local/libexec/kanata";
  signingDir = "/var/lib/kanata-signing";

  installSignedKanata = pkgs.writeShellScript "install-signed-kanata" ''
    set -euo pipefail
    umask 077

    src=/opt/homebrew/bin/kanata
    dest=${kanataBin}
    state=${signingDir}
    plist=/Library/LaunchDaemons/org.nixos.kanata.plist
    rcodesign=${lib.getExe' pkgs.rcodesign "rcodesign"}

    mkdir -p "$state"
    install -d -m 755 "$(dirname "$dest")"

    # Losing this key means granting the permissions again. Keep it root-only:
    # anything signed with it inherits kanata's keyboard access.
    if [[ ! -s "$state/identity.pem" ]]; then
      echo "creating kanata signing certificate..." >&2
      "$rcodesign" generate-self-signed-certificate -C /dev/null \
        --person-name kanata-local --validity-days 7300 \
        --pem-unified-filename "$state/identity.pem.tmp" >/dev/null
      mv -f "$state/identity.pem.tmp" "$state/identity.pem"
      rm -f "$state/source.sha256"
    fi

    # Work on a private copy so the hash matches exactly what gets signed.
    tmp="$dest.new"
    trap 'rm -f "$tmp"' EXIT
    cp -fL "$src" "$tmp"
    hash=$(/usr/bin/shasum -a 256 "$tmp" | cut -d ' ' -f 1)
    if [[ -x "$dest" && "$(cat "$state/source.sha256" 2>/dev/null || true)" == "$hash" ]]; then
      exit 0
    fi

    echo "signing kanata..." >&2
    chmod 755 "$tmp"
    "$rcodesign" sign -C /dev/null --pem-file "$state/identity.pem" \
      --timestamp-url none --binary-identifier local.kanata "$tmp" >/dev/null
    /usr/bin/codesign --verify --strict "$tmp"
    mv -f "$tmp" "$dest"
    echo "$hash" > "$state/source.sha256"

    # Re-register the daemon so launchd picks up the new binary.
    /bin/launchctl bootout system/org.nixos.kanata 2>/dev/null || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      if /bin/launchctl bootstrap system "$plist" 2>/dev/null; then
        exit 0
      fi
      sleep 1
    done
    echo "could not restart the kanata daemon" >&2
    exit 1
  '';
in
{
  # environment.systemPackages = with pkgs; [ kanata ];

  # Runs after the homebrew step, so it sees a freshly upgraded kanata.
  system.activationScripts.postActivation.text = ''
    ${installSignedKanata} || echo "warning: signing kanata failed, see above" >&2
  '';

  launchd.daemons = {
    karabiner-vhiddaemon = {
      serviceConfig = {
        ProgramArguments = [
          "/Library/Application Support/org.pqrs/Karabiner-DriverKit-VirtualHIDDevice/Applications/Karabiner-VirtualHIDDevice-Daemon.app/Contents/MacOS/Karabiner-VirtualHIDDevice-Daemon"
        ];
        KeepAlive = true;
        RunAtLoad = true;
      };
    };
    karabiner-vhidmanager = {
      serviceConfig = {
        ProgramArguments = [
          "/Applications/.Karabiner-VirtualHIDDevice-Manager.app/Contents/MacOS/Karabiner-VirtualHIDDevice-Manager"
          "activate"
        ];
        RunAtLoad = true;
      };
    };
    kanata = {
      serviceConfig = {
        ProgramArguments = [
          kanataBin
          "-c"
          "/Users/denrei/Projects/nix-config/hosts/common/optional/kanata/graphite_mac_callum.kbd"
          "--port"
          "10000"
        ];
        KeepAlive = true;
        RunAtLoad = true;
        StandardErrorPath = "/var/log/kanata.err.log";
        StandardOutPath = "/var/log/kanata.out.log";
      };
    };
  };
}
