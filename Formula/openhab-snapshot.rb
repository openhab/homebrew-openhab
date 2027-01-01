# DO NOT EDIT MANUALLY. Instead, edit the Template/openhab.rb file.
class OpenhabSnapshot < Formula
  desc "Homebrewed openHAB - Empowering the smart home"
  homepage "https://www.openhab.org/"
  url "https://openhab.jfrog.io/artifactory/libs-snapshot-local/org/openhab/distro/openhab/5.4.0-SNAPSHOT/openhab-5.4.0-20270101.200743-23.tar.gz"
  version "5.4.0-20270101.200743-23"
  sha256 "b6f18af22e1ecc2b362dac10e408a76fce205483345a66f76fb85e6e03373a0a"
  license "EPL-2.0"

  depends_on "openhab-cli"
  depends_on "openjdk@21" => :recommended

  conflicts_with "openhab", "openhab-milestone",
    because: "it provides a different version of openHAB"

  def openhab_home
    libexec
  end

  def openhab_addons
    openhab_home/"addons"
  end

  def openhab_runtime
    openhab_home/"runtime"
  end

  def openhab_conf
    etc/"openhab"
  end

  def openhab_default
    etc/"default/openhab-snapshot"
  end

  def openhab_userdata
    var/"lib/openhab"
  end

  def openhab_backups
    openhab_userdata/"backups"
  end

  def openhab_logs
    var/"log/openhab"
  end

  # Invoked by Homebrew to install openHAB.
  #
  # Puts user-immutable stuff (artefacts like scripts, JARs, OSGi bundles) into the Homebrew Cellar.
  # This method MUST not write to user-mutable directories.
  def install
    # Immediately abort if an instance of openHAB is running.
    # Run pgrep without a shell: a `sh -c` wrapper (e.g. dash on Linux) would match the pattern itself.
    if quiet_system "pgrep", "-f", "openhab.*java"
      odie "openHAB is running! Please stop the process before continuing.\n" \
           "If openHAB is running as Homebrew service, execute brew services stop --keep openhab-snapshot"
    end

    # Install start scripts & runtime (jars, OSGi bundles etc.)
    openhab_home.install_metafiles
    openhab_home.install "start.sh", "start_debug.sh"
    openhab_home.install "runtime"

    # Install the add-ons folder if not present
    openhab_home.install "addons" unless Dir.exist?(openhab_home/"addons")

    # Keep default configuration & userdata for post_install, so `brew postinstall` can be re-run
    pkgshare.install "conf", "userdata"

    # Write path variables to an env file
    env_file = openhab_home/"env"
    env_file.write <<~EOS
      OPENHAB_HOME="#{openhab_home}"
      OPENHAB_CONF="#{openhab_conf}"
      OPENHAB_RUNTIME="#{openhab_runtime}"
      OPENHAB_USERDATA="#{openhab_userdata}"
      OPENHAB_LOGDIR="#{openhab_logs}"
      OPENHAB_BACKUPS="#{openhab_backups}"
      JAVA_HOME="#{formula_opt_prefix("openjdk@21")}"
    EOS

    # Wrapper script for launching openHAB:
    # Supports both starting openHAB as a daemon and running it in the foreground.
    # Homebrew service is able to stop the daemon properly;
    # when running in the foreground, the logout command can be used to exit.
    (bin/"openhab-snapshot").write <<~EOS
      #!/bin/sh
      (
        # Load environment variables
        set -a
        . #{env_file}
        . #{openhab_default}
        [ -r #{openhab_conf}/.env ] && . #{openhab_conf}/.env
        set +a
        # Launch openHAB
        echo $(date +%Y-%m-%dT%H:%M:%S) Launching the openHAB runtime...
        exec #{openhab_runtime}/bin/karaf "$@"
      )
    EOS
    chmod 0755, bin/"openhab-snapshot"

    # Script to prepare the user-mutable directories (configuration, userdata) and to run the update tasks.
    # Invoked by post_install_steps with the env file and the directory holding the distro's conf & userdata.
    # Adapted from the [openHAB Distribution update script](https://github.com/openhab/openhab-distro/blob/main/distributions/openhab/src/main/resources/bin/update)
    (openhab_home/"homebrew-post-install").write <<~'EOS'
      #!/bin/bash
      set -euo pipefail

      set -a
      # shellcheck source=/dev/null
      . "$1"
      set +a
      dist=$2
      update_list=$OPENHAB_RUNTIME/bin/update.lst

      ohai() { printf '==> %s\n' "$*"; }
      opoo() { printf 'Warning: %s\n' "$*" >&2; }

      # Prints the openHAB version from the given version.properties file, if the file exists.
      read_version() {
        if [ -f "$1" ]; then
          awk '/^openhab-distro[[:space:]]*:/ {
            sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit
          }' "$1"
        fi
      }

      # Converts a version string (X.Y.Z, X.Y.Z-suffix or X.Y.Z.suffix) into major * 10000 + minor * 100 + patch.
      version_number() {
        local major minor patch
        IFS=. read -r major minor patch _ <<< "$1"
        major=${major%%[!0-9]*}
        minor=${minor%%[!0-9]*}
        patch=${patch%%[!0-9]*}
        echo $((10#${major:-0} * 10000 + 10#${minor:-0} * 100 + 10#${patch:-0}))
      }

      # Runs a command from the update list in the format CMD;PARAM1[;PARAM2][;PARAM3].
      run_command() {
        local line=$1 command param1 param2 param3
        line=${line//\$OPENHAB_USERDATA/$OPENHAB_USERDATA}
        line=${line//\$OPENHAB_CONF/$OPENHAB_CONF}
        line=${line//\$OPENHAB_HOME/$OPENHAB_HOME}
        IFS=';' read -r command param1 param2 param3 _ <<< "$line"

        case $command in
          DEFAULT)
            if [ -e "$param1" ]; then
              ohai "Adding '.bak' to $param1"
              mv "$param1" "$param1.bak"
            fi
            ;;
          DELETE)
            if [ -f "$param1" ]; then
              ohai "Deleting File: $param1"
              rm -f "$param1"
            fi
            ;;
          DELETEDIR)
            if [ -d "$param1" ]; then
              ohai "Deleting Directory: $param1"
              rm -rf "$param1"
            fi
            ;;
          MOVE)
            if [ -e "$param1" ]; then
              ohai "Moving: From $param1 to $param2"
              mkdir -p "$(dirname "$param2")"
              mv "$param1" "$param2"
            fi
            ;;
          REPLACE)
            if [ -f "$param3" ]; then
              ohai "Replacing: String $param1 to $param2 in file $param3"
              sed -i.bak -e "s:$param1:$param2:g" "$param3"
            fi
            ;;
          NOTE) ohai "$param1" ;;
          ALERT) opoo "$param1" ;;
        esac
      }

      # Runs the commands of a section of the update list for all versions newer than the installed version.
      scan_versioning_list() {
        local section=$1 message=$2 in_section=false in_new_version=false line line_version
        [ -f "$update_list" ] || return 0

        while IFS= read -r line || [ -n "$line" ]; do
          # Trim leading and trailing whitespace
          line=${line#"${line%%[![:space:]]*}"}
          line=${line%"${line##*[![:space:]]}"}
          case $line in
            '') ;;
            "[[$section]]") in_section=true ;;
            '[['*']]') if $in_section; then break; fi ;;
            '['*.*.*']')
              if $in_section; then
                line_version=${line#\[}
                line_version=${line_version%\]}
                if [ "$current_version_number" -lt "$(version_number "$line_version")" ]; then
                  in_new_version=true
                  ohai "$message $line_version"
                else
                  in_new_version=false
                fi
              fi
              ;;
            *) if $in_section && $in_new_version; then run_command "$line"; fi ;;
          esac
        done < "$update_list"
      }

      # Abort before changing anything if an instance of openHAB is running:
      # `brew postinstall` can be run on its own, without the check of the install step.
      if pgrep -f "openhab.*java" > /dev/null; then
        echo "Error: openHAB is running! Please stop the process before continuing." >&2
        echo "If openHAB is running as Homebrew service, execute brew services stop --keep openhab-snapshot" >&2
        exit 1
      fi

      current_version=$(read_version "$OPENHAB_USERDATA/etc/version.properties")
      new_version=$(read_version "$dist/userdata/etc/version.properties")
      is_upgrade=false
      # All snapshot builds of a release share the same version, so they are always handled as upgrade
      if [ -n "$current_version" ] && { [ "$new_version" != "$current_version" ] || [[ $new_version == *-SNAPSHOT ]]; }; then
        is_upgrade=true
        current_version_number=$(version_number "$current_version")
        # Snapshots, milestones and release candidates are older than the release itself
        case $current_version in
          *-*|*.*.*.*) current_version_number=$((current_version_number - 1)) ;;
        esac
        scan_versioning_list MSG "Important notes for version"
        scan_versioning_list PRE "Performing pre-update tasks for version"
      fi

      # Install the default configuration: identical files are skipped, changed files are installed as .dist-new
      ohai "Installing default configuration ..."
      find "$dist/conf" ! -type d -print0 | while IFS= read -r -d '' file; do
        target=$OPENHAB_CONF/${file#"$dist/conf/"}
        mkdir -p "$(dirname "$target")"
        if [ -e "$target" ]; then
          if cmp -s "$file" "$target"; then
            continue
          fi
          opoo "Installed new version of file $target as $(basename "$target").dist-new. Please check for changes!"
          target=$target.dist-new
        fi
        cp "$file" "$target"
      done

      # Install all system files on installation, only update those from the sysfiles list on upgrade.
      # version.properties is installed last, see the end of this script.
      if [ -z "$(ls -A "$OPENHAB_USERDATA")" ]; then
        ohai "Installing system files ..."
        cp -R "$dist/userdata/." "$OPENHAB_USERDATA"
      else
        ohai "Updating system files ..."
        if [ -f "$OPENHAB_RUNTIME/bin/userdata_sysfiles.lst" ]; then
          while IFS= read -r file || [ -n "$file" ]; do
            # Trim leading and trailing whitespace
            file=${file#"${file%%[![:space:]]*}"}
            file=${file%"${file##*[![:space:]]}"}
            if [ -n "$file" ] && [ "$file" != version.properties ] && [ -e "$dist/userdata/etc/$file" ]; then
              mkdir -p "$(dirname "$OPENHAB_USERDATA/etc/$file")"
              cp "$dist/userdata/etc/$file" "$OPENHAB_USERDATA/etc/$file"
            fi
          done < "$OPENHAB_RUNTIME/bin/userdata_sysfiles.lst"
        fi
      fi
      # Ensure the backup directory exists (must NOT be done before copying the system files)
      mkdir -p "$OPENHAB_BACKUPS"

      # Remove caches to avoid Karaf issues on upgrade
      ohai "Clearing cache ..."
      rm -rf "$OPENHAB_USERDATA/cache" "$OPENHAB_USERDATA/tmp" "$OPENHAB_USERDATA/marketplace" "$OPENHAB_USERDATA/kar"

      if $is_upgrade; then
        scan_versioning_list POST "Performing post-update tasks for version"
      fi

      # Run the openHAB JSON database upgrade tool, showing its error output only if it fails
      if [ -d "$OPENHAB_USERDATA/jsondb" ]; then
        ohai "Starting JSON database update ..."
        if errors=$(unset _JAVA_OPTIONS; "$JAVA_HOME/bin/java" -jar "$OPENHAB_RUNTIME/bin/upgradetool.jar" 2>&1 >&3); then
          ohai "JSON database updated successfully."
        else
          printf '%s\n' "$errors" >&2
          opoo "Update tool failed, please check the openHAB website (www.openhab.org)" \
            "for manual update instructions."
        fi
      fi 3>&1

      # Install version.properties last: it marks the update as done.
      # If a step above fails, a re-run still detects the upgrade and runs the update tasks again.
      mkdir -p "$OPENHAB_USERDATA/etc"
      cp "$dist/userdata/etc/version.properties" "$OPENHAB_USERDATA/etc/version.properties"
    EOS
    chmod 0755, openhab_home/"homebrew-post-install"
  end

  # Invoked by Homebrew after installation is finished.
  #
  # Prepares user-mutable stuff (configuration, runtime data, logs) and executes post install tasks.
  post_install_steps do
    mkdir_p "openhab", base: :etc
    mkdir_p "lib/openhab", base: :var
    mkdir_p "log/openhab", base: :var

    # Move the default file from its legacy location
    if_path_exists "openhab/default", base: :etc do
      unless_path_exists "default/openhab-snapshot", base: :etc do
        move "openhab/default", "default/openhab-snapshot", source_base: :etc, target_base: :etc
        warn "Moved legacy default file {{etc}}/openhab/default to {{etc}}/default/openhab-snapshot"
      end
    end

    # Install the `etc/default/openhab-snapshot` file if not present.
    # It is the equivalent of the `/etc/default/openhab` file on Deb/Rpm installations.
    # Adapted from the [openHAB Linuxpkg resources](https://github.com/openhab/openhab-linuxpkg/blob/main/resources/etc/default/openhab).
    write_file "default/openhab-snapshot", <<~EOS, base: :etc, overwrite: false
      # openHAB service options

      #########################
      ## PORTS
      ## The ports openHAB will bind its HTTP/HTTPS web server to.

      OPENHAB_HTTP_PORT=8080
      OPENHAB_HTTPS_PORT=8443

      #########################
      ## HTTP(S) LISTEN ADDRESS
      ##  The listen address used by the HTTP(S) server.
      ##  0.0.0.0 (default) allows a connection from any location
      ##  127.0.0.1 only allows the local machine to connect

      OPENHAB_HTTP_ADDRESS=0.0.0.0

      #########################
      ## JAVA OPTIONS
      ## Additional options for the JAVA_OPTS environment variable.
      ## These will be appended to the execution of the openHAB Java runtime in front of all other options.
      ##
      ## A couple of independent examples:
      ##   EXTRA_JAVA_OPTS="-Dgnu.io.rxtx.SerialPorts=/dev/ttyZWAVE:/dev/ttyUSB0:/dev/ttyS0:/dev/ttyS2:/dev/ttyACM0:/dev/ttyAMA0"
      ##   EXTRA_JAVA_OPTS="-Djna.library.path=/lib/arm-linux-gnueabihf/ -Duser.timezone=Europe/Berlin -Dgnu.io.rxtx.SerialPorts=/dev/ttyZWave"

      EXTRA_JAVA_OPTS="-Djna.library.path={{HOMEBREW_PREFIX}}/lib/"
    EOS

    run "homebrew-post-install", base: :libexec, args: ["{{libexec}}/env", "{{pkgshare}}"], print_stdout: true
  end

  service do
    # Start Karaf in server mode to run as foreground process, but do not open the console
    # See https://svn.apache.org/repos/asf/karaf/site/production/manual/latest/start-stop.html
    run [opt_bin/"openhab-snapshot", "server"]
    working_dir opt_libexec
    log_path var/"log/openhab/homebrew.openhab.service.out.log"
    error_log_path var/"log/openhab/homebrew.openhab.service.err.log"
    keep_alive crashed: true
  end

  def caveats
    <<~EOS
      openHAB - empowering the smart home

      Website:       https://www.openhab.org
      Documentation: https://www.openhab.org/docs

      Directories:
        OPENHAB_HOME:     #{openhab_home}
        OPENHAB_CONF:     #{openhab_conf}
        OPENHAB_RUNTIME:  #{openhab_runtime}
        OPENHAB_USERDATA: #{openhab_userdata}
        OPENHAB_LOGDIR:   #{openhab_logs}
        OPENHAB_BACKUPS:  #{openhab_backups}

      To run openHAB manually:
        openhab-snapshot

      To run openHAB as a background service:
        brew services start openhab-snapshot

      To avoid unexpected updates, pin the version:
        brew pin openhab-snapshot
      To unpin the version:
        brew unpin openhab-snapshot

      It is also recommended to pin the OpenJDK version as any change to the Java package revokes the
      Local Network access permission for Java. To enable it again, graphically log into macOS, go to
      the Settings -> Privacy & Security -> Local Network section and enable the toggle for Java.
      To pin the OpenJDK version:
        brew pin openjdk@21

      To install the add-ons KAR for offline use:
        curl -L --output-dir #{openhab_addons} -o openhab-addons-5.4.0-20270101.200743-23.kar https://openhab.jfrog.io/artifactory/libs-snapshot-local/org/openhab/distro/openhab-addons/5.4.0-SNAPSHOT/openhab-addons-5.4.0-20270101.200743-23.kar
      To verify its checksum:
        echo "4e62ea95c8963d9fbbaa2487e839faad7750d5d5d82573fdc7ead3b1beede813 #{openhab_addons}/openhab-addons-5.4.0-20270101.200743-23.kar" | sha256sum -c -
    EOS
  end

  test do
    assert_path_exists openhab_home, "Home is missing"
    assert_path_exists openhab_addons, "Add-ons directory is missing"
    assert_path_exists openhab_runtime, "Runtime directory is missing"
    assert_path_exists openhab_runtime/"bin/karaf", "Karaf binary is missing"
    assert_path_exists openhab_conf, "Configuration directory missing"
    assert_path_exists openhab_default, "default file is missing"
    assert_path_exists openhab_userdata, "Userdata directory missing"
    assert_path_exists openhab_logs, "Logs directory is missing"
  end
end
