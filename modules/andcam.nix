{ config, pkgs, ... }:
let
  andcam = pkgs.writeShellApplication {
    name = "andcam";
    runtimeInputs = with pkgs; [
      android-tools
      coreutils
      gawk
      libnotify
      scrcpy
    ];
    text = ''
      camera="back"
      pid=""
      selector=""
      status=0

      state_home=$(printenv XDG_STATE_HOME || true)
      if [[ -n "$state_home" ]]; then
        state_dir="$state_home/andcam"
      else
        state_dir="$HOME/.local/state/andcam"
      fi
      state_file="$state_dir/wifi-address"
      rotation_file="$state_dir/rotation"

      cleanup() {
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
          kill "$pid" 2>/dev/null || true
          wait "$pid" 2>/dev/null || true
        fi
      }

      trap cleanup EXIT
      trap 'exit 129' HUP
      trap 'exit 130' INT
      trap 'exit 143' TERM

      usb_state() {
        local state
        state=$(adb -d get-state 2>/dev/null || true)
        printf '%s' "$state" | tr -d '[:space:]'
      }

      usb_present() {
        [[ "$(usb_state)" == "device" ]]
      }

      usb_unauthorized() {
        [[ "$(usb_state)" == "unauthorized" ]]
      }

      wifi_connected() {
        local addr="$1"
        local state
        [[ -n "$addr" ]] || return 1
        state=$(adb -s "$addr" get-state 2>/dev/null || true)
        state=$(printf '%s' "$state" | tr -d '[:space:]')
        [[ "$state" == "device" ]]
      }

      normalize_addr() {
        local addr="$1"
        addr=$(printf '%s' "$addr" | tr -d '[:space:]')
        if [[ -z "$addr" ]]; then
          return 1
        fi
        if [[ "$addr" != *:* ]]; then
          addr="$addr:5555"
        fi
        if [[ ! "$addr" =~ ^[A-Za-z0-9._-]+:[0-9]+$ ]]; then
          return 1
        fi
        printf '%s\n' "$addr"
      }

      save_addr() {
        local addr="$1"
        mkdir -p "$state_dir" 2>/dev/null || true
        chmod 700 "$state_dir" 2>/dev/null || true
        printf '%s\n' "$addr" > "$state_file" 2>/dev/null || true
        chmod 600 "$state_file" 2>/dev/null || true
      }

      save_rotation() {
        mkdir -p "$state_dir" 2>/dev/null || true
        chmod 700 "$state_dir" 2>/dev/null || true
        printf '%s\n' "$rotation" > "$rotation_file" 2>/dev/null || true
        chmod 600 "$rotation_file" 2>/dev/null || true
      }

      detect_phone_ip() {
        local ip
        ip=$(adb -d shell ip route 2>/dev/null | tr -d '\r' | gawk '/dev wlan/ { for (i = 1; i <= NF; i++) if ($i == "src") { print $(i + 1); exit } }' || true)
        if [[ -z "$ip" ]]; then
          ip=$(adb -d shell ip -4 addr show 2>/dev/null | tr -d '\r' | gawk '
            /^[0-9]+: wlan[0-9]+:/ { wlan = 1; next }
            /^[0-9]+: / { wlan = 0 }
            wlan && /inet / { sub(/\/.*/, "", $2); print $2; exit }
          ' || true)
        fi
        if [[ -n "$ip" ]]; then
          printf '%s\n' "$ip"
          return 0
        fi
        return 1
      }

      try_connect() {
        local addr="$1"
        local output state

        output=""
        for _ in 1 2; do
          adb disconnect "$addr" >/dev/null 2>&1 || true
          output=$(timeout 5 adb connect "$addr" 2>&1 || true)
          sleep 0.4

          state=$(adb -s "$addr" get-state 2>/dev/null || true)
          state=$(printf '%s' "$state" | tr -d '[:space:]')
          case "$state" in
            device)
              return 0
              ;;
            unauthorized)
              notify-send "Android Virtual Camera" \
                "Accept the debugging prompt on your phone."
              printf 'Phone is unauthorized. Accept the debugging prompt on the phone.\n' >&2
              return 2
              ;;
          esac
        done

        printf 'Could not connect to %s.\n' "$addr" >&2
        if [[ -n "$output" ]]; then
          printf '%s\n' "$output" >&2
        fi
        return 1
      }

      prompt_for_addr() {
        local input addr
        while true; do
          printf 'Phone Wi-Fi IP (or IP:port, default port 5555): ' >&2
          if ! IFS= read -r input; then
            return 1
          fi
          if [[ -z "$input" ]]; then
            return 1
          fi
          addr=$(normalize_addr "$input" || true)
          if [[ -n "$addr" ]]; then
            printf '%s\n' "$addr"
            return 0
          fi
          printf 'Invalid address. Enter an IPv4 address or hostname, optionally with :port.\n' >&2
        done
      }

      wait_for_usb() {
        for _ in 1 2 3 4 5 6 7 8 9 10; do
          if usb_present; then
            return 0
          fi
          sleep 1
        done
        return 1
      }

      ensure_wifi_over_usb() {
        local addr detected
        detected=$(detect_phone_ip || true)
        addr=""
        if [[ -n "$detected" ]]; then
          addr=$(normalize_addr "$detected" || true)
        fi
        if [[ -z "$addr" ]]; then
          addr="$saved_addr"
        fi
        if [[ -z "$addr" ]]; then
          printf '\nUSB connected, but no phone Wi-Fi IP was detected.\n'
          printf 'Make sure Wi-Fi is enabled on the phone. Continuing with USB.\n'
          return 1
        fi

        printf '\nConfiguring wireless ADB over USB (%s)...\n' "$addr"
        if ! timeout 10 adb -d tcpip 5555 >/dev/null 2>&1; then
          printf 'Could not enable TCP/IP mode. Continuing with USB.\n'
          return 1
        fi
        sleep 1

        if try_connect "$addr"; then
          save_addr "$addr"
          saved_addr="$addr"
          printf 'Wireless ADB ready: %s\n' "$addr"
          return 0
        fi

        printf 'Could not verify wireless ADB. Continuing with USB.\n'
        return 1
      }

      start_camera() {
        scrcpy "$selector" \
          --video-source=camera \
          --camera-facing="$camera" \
          --capture-orientation="$rotation" \
          -m1280 \
          --camera-ar=16:9 \
          --camera-fps=30 \
          --no-audio \
          --no-video-playback \
          --stay-awake \
          --verbosity=warn \
          --v4l2-sink=/dev/video10 &
        pid=$!
      }

      stop_camera() {
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
          kill "$pid" 2>/dev/null || true
          wait "$pid" 2>/dev/null || true
          sleep 0.3
        fi
        pid=""
      }

      print_help() {
        printf 'Camera: %s, rotation: %s degrees\n' "$camera" "$rotation"
        printf 'Keys:\n'
        printf '  c  switch front/back camera\n'
        printf '  t  rotate 90 degrees\n'
        printf '  r  forget saved Wi-Fi address\n'
        printf '  h  show these keys\n'
        printf '  q  quit\n\n'
      }

      saved_addr=""
      if [[ -r "$state_file" ]]; then
        IFS= read -r saved_addr < "$state_file" || true
        saved_addr=$(printf '%s' "$saved_addr" | tr -d '[:space:]')
        if [[ -n "$saved_addr" ]]; then
          saved_addr=$(normalize_addr "$saved_addr" || true)
        fi
      fi

      rotation=0
      if [[ -r "$rotation_file" ]]; then
        IFS= read -r rotation < "$rotation_file" || true
        rotation=$(printf '%s' "$rotation" | tr -d '[:space:]')
        case "$rotation" in
          0|90|180|270) ;;
          *) rotation=0 ;;
        esac
      fi

      adb start-server >/dev/null 2>&1 || true

      usb_unauth=0
      if usb_unauthorized; then
        usb_unauth=1
        printf 'USB device is connected but unauthorized. Accept the debugging prompt on your phone.\n' >&2
      fi

      if usb_present; then
        if [[ -z "$saved_addr" ]] || ! wifi_connected "$saved_addr"; then
          ensure_wifi_over_usb || true
        fi

        if wait_for_usb; then
          selector="-d"
          printf 'Using USB device.\n'
        elif [[ -n "$saved_addr" ]] && wifi_connected "$saved_addr"; then
          selector="-e"
          printf 'Using Wi-Fi device at %s.\n' "$saved_addr"
        else
          notify-send "Android Virtual Camera" \
            "USB device disappeared and Wi-Fi is not connected."
          exit 1
        fi
      else
        if [[ -n "$saved_addr" ]] && wifi_connected "$saved_addr"; then
          selector="-e"
          printf 'Using saved Wi-Fi device at %s.\n' "$saved_addr"
        elif [[ -n "$saved_addr" ]]; then
          printf 'Trying saved Wi-Fi address %s...\n' "$saved_addr"
          if try_connect "$saved_addr"; then
            selector="-e"
            printf 'Using Wi-Fi device at %s.\n' "$saved_addr"
          else
            status=$?
            if [[ "$status" -eq 2 ]]; then
              exit 1
            fi
            printf 'Saved Wi-Fi address is not reachable.\n'
          fi
        fi

        if [[ -z "$selector" ]]; then
          if [[ "$usb_unauth" -eq 1 ]]; then
            notify-send "Android Virtual Camera" \
              "Accept the debugging prompt on your phone, then run andcam again."
            printf 'USB is connected but unauthorized. Accept the debugging prompt, then run andcam again.\n' >&2
            exit 1
          fi
          if addr=$(prompt_for_addr); then
            if try_connect "$addr"; then
              save_addr "$addr"
              saved_addr="$addr"
              selector="-e"
              printf 'Using Wi-Fi device at %s.\n' "$addr"
            else
              status=$?
              if [[ "$status" -eq 2 ]]; then
                exit 1
              fi
              printf '\nCould not connect to %s.\n' "$addr"
              printf 'Check that the phone is on the same network and the IP is current.\n'
              printf 'If the phone was rebooted, connect USB once and run andcam again; it will enable wireless ADB automatically.\n'
              exit 1
            fi
          else
            printf 'No address entered. Connect USB once and run andcam again.\n'
            exit 1
          fi
        fi
      fi

      if [[ -z "$selector" ]]; then
        notify-send "Android Virtual Camera" "No Android device available."
        exit 1
      fi

      start_camera
      printf 'Android Virtual Camera\n'
      printf 'Output: /dev/video10\n\n'
      print_help

      while true; do
        if ! kill -0 "$pid" 2>/dev/null; then
          wait "$pid" || status=$?
          if [[ "$status" -ne 0 ]]; then
            printf '\nscrcpy exited with status %s.\n' "$status"
          else
            printf '\nscrcpy exited.\n'
          fi
          exit "$status"
        fi

        if IFS= read -r -s -n 1 -t 1 key; then
          case "$key" in
            c|C)
              if [[ "$camera" == "back" ]]; then
                camera="front"
              else
                camera="back"
              fi
              printf '\nSwitching to %s camera...\n' "$camera"
              stop_camera
              start_camera
              ;;
            t|T)
              rotation=$(( (rotation + 90) % 360 ))
              save_rotation
              printf '\nRotating camera to %s degrees...\n' "$rotation"
              stop_camera
              start_camera
              ;;
            r|R)
              rm -f "$state_file" 2>/dev/null || true
              saved_addr=""
              printf '\nCleared saved Wi-Fi address. Restart andcam to configure a new one.\n'
              ;;
            h|H|\?)
              printf '\n'
              print_help
              ;;
            q|Q)
              break
              ;;
          esac
        fi
      done
    '';
  };
in
{
  home.packages = [
    andcam
    pkgs.android-tools
    pkgs.v4l-utils
  ];

  xdg.desktopEntries.andcam = {
    name = "Android Virtual Camera";
    comment = "Use the phone camera as a virtual webcam (c: front/back, t: rotate, q: quit)";
    exec = "${config.programs.ghostty.package}/bin/ghostty -e ${andcam}/bin/andcam";
    icon = "camera-web";
    terminal = false;
    categories = [
      "AudioVideo"
      "Video"
    ];
  };
}
