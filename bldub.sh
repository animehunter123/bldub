#!/bin/bash

# Description: Bash Script to build a Dev Ubuntu Coding Host with DockerCE/Ansible, as well as... 3 containers for testing anything via a bash menu!!!!!!!!!
# Source: https://github.dev/animehunter123/bldub

# LXC SNAPSHOT COMMAND: lxc snapshot poop02 FRESH ; lxc restore poop02 FRESH
# LXC EXPORT COMMAND: lxc export ub01 phoronix01.tar.gz
# LXC IMPORT COMMAND: lxc import phoronix01.tar.gz
# LXC PUBLISH COMMAND (ONLY IF YOU WANT IT LISTED AS A IMAGE): lxc publish ub01/phoronix --alias phoronix01

# TODO: FEDORA (This worked in Ubuntu, but I need a way to make fedora's, since I already apt installed lxc-templates!), I.E THIS COMMAND >>> sudo lxc-create -t download -n my_fedora_container -- -d fedora -r 41 -a amd64
# TODO: DOCKER01 - I want a lxc build docker01, with dockerce ready to go...

# TODO: Make a GuiDevApps Menu for VSCode and Meteor + Lazyvim, @@AND@@ prompt which USER to run these installs as, and that way they arent root!!
# TODO: I need to make PORTABLE VSCODE HERE, then chmod and allow ANYONE TO USE IT!!! <---------------- - -- -this is cool idea
# TODO: Curl docker01:5000 as user lmadmin NOT WORKING B/c ETC HOSTS, but IT WORKS AS ROOT WHY!?!?!?
# TODO: Sometimes ub01/ub02 changes ip addresses after reboot, how do i cronjob or fix this?
# TODO: I NEED TO MAKE SUDO PASSWORDLESS
# TODO: Need Neovim + Lazyvim
# TODO: Need to pin Brave/VSCode/Terminator/Kate to your KDE panel at the bottom of the screen, desktop shortcut atm is OK
# TODO: allow running the script multiple times without breaking .bashrc and fishrc
# TODO: add a check if lxd init isnt done, do it before launching ub01lxc

# Exit if not root
if [ "$(id -u)" -ne 0 ]; then
  echo "This script must be run as root" >&2
  exit 1
fi

echo "
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
This script makes the kubuntu host a docker_or_lxd server with ansible cli ready to go. 
(NOTE THIS REQUIRES: UBUNTU >=2404 FLAVOR + SNAPD (VSCode/Brave) if you want)
- Read the menu below carefully!!! (Launching: ~~MAIN MENU~~ in bash code.)
- Follow the prompts and watch your shell, i.e. lightdm/sddm install prompts etc.
$(tput setaf 3)- ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
- ~ You can launch lxd: ./bldub.sh l k8ctl01                        ~
- ~ Which is basically:  lxc launch images:debian/13/cloud pve01    ~
- ~ You can delete all lxd:   ./bldub.sh d                          ~
- ~ To take/restore snapshots:                                      ~
- ~   lxc snapshot poop02 FRESH                                     ~
- ~   lxc restore poop02 FRESH                                      ~
- ~   lxc file pull -r poop02/home/user01/myApp01 .                 ~
- ~   lxc file push -r ./myApp01 poop03/home/user01/                ~
- ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~$(tput sgr0)
- Remember that MAC OS will GET HOT so ENABLE SLEEP AFTER 20 MIN OF IDLE OR SHUTDOWN IN THE VM??????????????????CMD W in UTM FTW!
- NOTE I DISABLED: /mnt/hgfs b/c sometimes uses 100% cpu (step1 OS Prep)
@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@
"

run_build_development_environment() {
  echo "Building the Host OS Dev Environment with Docker CE and Ansible..."

  read -p "READ THE FOLLOWING CAREFULLY
    * This will update and install YOUR HOST 
    * This script currently will create a ~/.ssh/id_rsa if it doesnt exist...
    * You may need to answer prompts, or ctrl+C and restart this script as needed. 
    * VERY IMPORTANT ====> Make sure you DO NOT HAVE /mnt/hgfs VMWARE SHARED DATA ===> WE WILL FORCE UNMOUNT IT NOW JUST IN CASE SO REBOOT AFTER THIS COMMAND!!!!!!!!!!!
    mounted for step1 (OS Prep) !!!!!!!!!!!!!!!!

    PRESS ENTER TO CONTINUE or CTRL C TO QUIT"

  # Begin of Setup for docker host, ansible, an/sshd terminator/vscode/byobu.
  echo "OK: Starting to prepare the DEVELOPMENT ENVIRONMENT CONFIGURATION for this HOST..."

  # VERBOS INSTALLS: Install a package but with normal prompt wizards. (So that I can get this prompt over with faster)
  sudo DEBIAN_FRONTEND=noninteractive apt install -y iperf3

  echo "SNAP: Installing vscode via snap/snapd!!!"
  sudo ln -s /var/lib/snapd/snap /snap # Workaround to make sure fedora44 also gets vscode
  snap install code --classic

  echo "Installing Grub Customizer (life saver)... (NOT WORKING ATRM BUT LEF IT IN HEREEEEEEEEEEEE)"
  # add-apt-repository -y ppa:trebelnik-stefina/grub-customizer
  apt update -y
  apt install -y grub-customizer

  echo "SNAP: Installing zed via curl (and disabling signin, ai, autoupdate, cursorblink,trustworkspaces)!!!"
  apt install -y curl
  dnf install -y curl
  curl -f https://zed.dev/install.sh | sh
  fish_add_path -U $HOME/.local/bin
  printf "export ZED_ALLOW_EMULATED_GPU=1;\n" >>/etc/bash.bashrc
  mkdir -p $HOME/.config/zed/
  touch $HOME/.config/zed/settings.json
  echo '
// Zed settings
// For information on how to configure Zed, see the Zed
// documentation: https://zed.dev/docs/configuring-zed
{
  "title_bar": {
    "show_sign_in": false
  },
  "auto_update": false,
  "disable_ai": true,
  "cursor_blink": false,
  "telemetry": {
    "diagnostics": false,
    "metrics": false
  },
  "session": {
    "trust_all_worktrees": true
  },
  "vim_mode": true,
  "ui_font_size": 16,
  "buffer_font_size": 15,
  "theme": {
    "mode": "system",
    "light": "Ayu Light",
    "dark": "Ayu Dark",
  },
}
' >$HOME/.config/zed/settings.json

  snap install brave #Webdev most def.

  #Just in case mlocate3/locate is still trying to index your MOUNTPOINTS
  umount /mnt/hgfs 2>/dev/null 1>/dev/null
  dpkg --configure -a

  # lxd / lxc cachyOS leftover stuff cleanup to keep it idiomatic/persistant state
  sudo systemctl stop lxd lxd.socket
  sudo rm -f /var/lib/lxd/unix.socket
  sudo btrfs subvolume delete /var/lib/lxd/storage-pools/default --recursive
  sudo systemctl stop lxd lxd.socket
  for subvol in $(sudo btrfs subvolume list -o /var/lib/lxd/ | awk '{print $NF}' | tac); do
    sudo btrfs subvolume delete "/var/lib/lxd/$subvol"
  done
  sudo rm -rf /var/lib/lxd
  sudo systemctl start lxd.socket
  sudo systemctl start lxd

  echo "SNAP: Installing lxd because it just rocks (without running 'lxd init')"
  sudo dnf install -y snapd
  sudo dnf install -y snap
  snap install lxd
  dnf install -y lxd
  yes | pacman -S --noconfirm --needed lxd 2>/dev/null || echo "Archlinux pacman Failed to install $package"

  # export DEBIAN_FRONTEND=noninteractive # I DISABLED THIS TO ENSURE THAT YOU FOLLOW THE PROMPTS!!!!!!!!!!!
  export ACCEPT_EULA=Y

  # yes | NEEDRESTART_MODE=a DEBIAN_FRONTEND=noninteractive apt remove -y needrestart
  yes | NEEDRESTART_MODE=a apt remove -y needrestart

  # Pre-seed Postfix configuration (To prevent Kub2404 from prompting for the Postfix options during upgrade)
  echo "postfix postfix/main_mailer_type select No configuration" | debconf-set-selections
  echo "postfix postfix/mailname string $(hostname -f)" | debconf-set-selections
  # DEBIAN_FRONTEND=noninteractive apt-get remove -y needrestart
  apt-get remove -y needrestart
  apt-get update -y
  apt-get upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold"

  # yes | DEBIAN_FRONTEND=noninteractive apt-get update -y --fix-missing
  yes | apt-get update -y --fix-missing
  # yes | DEBIAN_FRONTEND=noninteractive apt-get upgrade -y
  yes | apt-get upgrade -y
  yes | pacman -Syu --noconfirm # for archlinux version of "apt update AND apt UPGRADE RIGHT NOWWWWWWWWWW!!!!!!!!!!!!!!!!"

  # Disable unattended upgrades and prevent automatic updates in Ubuntu 24.04
  sudo systemctl disable --now unattended-upgrades &

  # Wireshark ignoring the prompt, workaround
  sudo echo wireshark-common wireshark-common/install-setuid boolean true | sudo debconf-set-selections
  # sudo DEBIAN_FRONTEND=noninteractive apt-get install --force-confold -y wireshark-common
  sudo apt-get install --force-confold -y wireshark-common
  yes | pacman -Sy --noconfirm paru

  # SILENT INSTALLS: Create the list of packages
  packages=(
    paru vim vim-gtk3 python3-pip 7zip p7zip-full ansible apt-utils arping baobab build-essential byobu bzip2
    cifs-utils cmake cockpit curl dos2unix emacs expect ffmpeg findutils firefox ftp g++ gcc git
    glances gparted gzip gpg htop iotop k3b krdc less logrotate lshw lsof make meld
    mlocate mtr mysql-client nano ncdu neofetch net-tools nethogs nfs-common nfs-kernel-server nginx
    nmap open-vm-tools open-vm-tools-desktop openssh-server partitionmanager pssh python-is-python3 python3-pip python3-venv qdirstat kate
    remmina rsync sed ssh sshfs sudo tcpdump telnet terminator timeshift tshark tcpdump usb-creator-gtk
    wget whois wireshark xclip xz-utils rofi locate docker-compose chromium-browser htop btop fish lxc lxc-templates lxcfs cmake
    guake xclip createrepo-c iftop nload gcc open-vm-tools gtkmm3 libxtst mesa pandoc ghostty clang dos2unix sshpass
  )

  # Iterate through the list and install each package (Future proofing this script in case pknames chnge)
  for package in "${packages[@]}"; do
    echo "Installing $package..."
    # yes | NEEDRESTART_MODE=a DEBIAN_FRONTEND=noninteractive sudo apt install -y --fix-missing "$package" || echo "Failed to install $package"
    NEEDRESTART_MODE=a sudo apt install -y --fix-missing "$package" || echo "Apt Failed to install $package"
    #    yes | NEEDRESTART_MODE=a sudo yum install -y "$package" 2>/dev/null || echo "Dnf Failed to install $package"
    yes | NEEDRESTART_MODE=a dnf install -y "$package" 2>/dev/null || echo "Dnf Failed to install $package"
    yes | pacman -S --noconfirm --needed "$package" 2>/dev/null || echo "Archlinux pacman Failed to install $package"
    # yes | paru -S --noconfirm --needed "$package" 2>/dev/null || echo "Archlinux pacman Failed to install $package"
  done

  # Enable my git
  git config --global user.email "you@example.com"
  git config --global user.name "Your Name"

  # Enable Fedora Dev Tools (Forcefully and dangerously!!!)
  dnf groupinstall "Development Tools" -y --allowerasing
  dnf group install "development-tools" # >Fedora44 dnf (v5 method)

  # lxd / lxc cachyOS leftover stuff cleanup to keep it idiomatic/persistant state
  sudo systemctl stop lxd lxd.socket
  sudo rm -f /var/lib/lxd/unix.socket
  sudo btrfs subvolume delete /var/lib/lxd/storage-pools/default --recursive
  sudo systemctl stop lxd lxd.socket
  for subvol in $(sudo btrfs subvolume list -o /var/lib/lxd/ | awk '{print $NF}' | tac); do
    sudo btrfs subvolume delete "/var/lib/lxd/$subvol"
  done
  sudo rm -rf /var/lib/lxd
  sudo systemctl start lxd.socket
  sudo systemctl start lxd

  # THIS SECTION IS FOR ENABLING MODPROBE DUMMY mode so that kubespray will properly install kubernetes on LXD CONTAINERS!!!!!!!!!!!!
  echo "For Kubernetes k8s with kubespray'ing the innards of lxds, its important to sudo modprobe dummy... enabling this permanently..."
  sudo modprobe dummy
  snap install lxd # Running it again
  dnf install -y lxd
  yes | pacman -S --noconfirm --needed lxd 2>/dev/null || echo "Archlinux pacman Failed to install $package"

  # Function to add module to modules-load.d
  add_to_modules_load() {
    echo "Adding dummy module to /etc/modules-load.d/dummy.conf"
    echo "dummy" >/etc/modules-load.d/dummy.conf
    echo "Module added successfully."
  }
  # Function to add module to /etc/modules
  add_to_etc_modules() {
    echo "Adding dummy module to /etc/modules"
    if grep -q "^dummy$" /etc/modules; then
      echo "Module already exists in /etc/modules."
    else
      echo "dummy" >>/etc/modules
      echo "Module added successfully."
    fi
  }
  # Main execution
  echo "Adding dummy module for automatic loading at boot"
  # Try modules-load.d method first
  if [ -d "/etc/modules-load.d" ]; then
    add_to_modules_load
  else
    echo "/etc/modules-load.d directory not found. Falling back to /etc/modules method."
    add_to_etc_modules
  fi
  # Load the module immediately
  echo "Loading dummy module now"
  modprobe dummy
  echo "OK DONE, remember after a reboot to check if dummy module is loaded, via: lsmod|grep -i dummy  "

  # @@@@@@ OOM KILLER STUFF I DISABLED SOME STUFF BUT IT HELPED BUT BLACKBLUESCREENED A TEST ONCE
  # Disable the Ub2604 oomd memory killer b/c it stops rust compiles on VMs...
  sudo systemctl disable --now systemd-oomd
  sudo systemctl mask systemd-oomd
  # Set Strict Overcommit AND allow 100% RAM allocation
  #  sudo sysctl -w vm.overcommit_memory=2
  # sudo sysctl -w vm.overcommit_ratio=100
  # Make the changes persistent across reboots
  #echo "vm.overcommit_memory=2" | sudo tee -a /etc/sysctl.conf
  #echo "vm.overcommit_ratio=100" | sudo tee -a /etc/sysctl.conf

  # THE LATEST NODE, New cool way I found... (I think... this will work with.... Fedora/RHEL/ROCKY too?)
  curl -fsSL https://deb.nodesource.com/setup_current.x | sudo -E bash -
  sudo apt-get install -y nodejs
  dnf install -y nodejs # because rocky APP repo by default has it! then you can do "npx vite --host" to run on 0.0.0.0 or whatever.

  echo "Installing mdview to serve out md files from your notes...
  this is done via: pip install md-viewer-py 
  this is servdvia: mdview --host 0.0.0.0 --readonly"
  pip3 install md-viewer-py --break-system-packages

  new_password="P@ssw0rd"
  set new_password P@ssw0rd
  echo Launching... "$user:$new_password"
  echo "$user:$new_password" | chpasswd
  echo "Finished running commands for user: $user"
  echo "----------------------------------------"

  for user_home in /home/*; do
    if [ -d "$user_home" ]; then
      user=$(basename "$user_home")
      run_commands_for_user $user $user_home
      echo OK RUNNING chown -R $user:$user /home/$user
      chown -R $user:$user /home/$user 2>/dev/null
    fi
  done

  # DISABLEDDDDDDDDDDDDDDDDDDDDD IDK
  # echo "Installing webmin for dhcp group management of iscdhcp or whatever its called."
  # curl -fsSL https://raw.githubusercontent.com/webmin/webmin/master/webmin-setup-repo.sh
  # sudo apt update && sudo apt install --install-recommends -y webmin
  # sudo dnf install -y webmin

  # DISABLEDDDDDDDDDDDDDDDDDDDDD IDK
  # The omarchy VMs have a VBLBAKC SCREEN IN VMAWRWRE WROIKRSATQA SO THIS IS A WORKAROUND!!
  #mkdir -p ~/.config/hypr
  #touch ~/.config/hypr/hyprland.lua
  #echo '
  #-- # THIS IS SO THAT VMWARE CAN SEE HYPER GRAPHICS!!! LAME WORKAROUND LMAO!!!
  #hl.env("LIBGL_ALWAYS_SOFTWARE", "1")
  #
  #' >> ~/.config/hypr/hyprland.lua

  # NOW LETS GET MINICONDA IN HERE!!!
  apt install -y wget
  dnf install -y wget
  dnf install -y conda 2>/dev/null
  echo "Ubuntu environment detected. Proceeding with Conda installation."
  wget https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh -O miniconda.sh
  bash miniconda.sh -b -p $HOME/miniconda
  $HOME/miniconda/bin/conda init bash
  $HOME/miniconda/bin/conda init fish
  source ~/.bashrc
  conda config --set auto_activate_base false
  conda --version
  echo "Conda installation complete. Please restart your terminal or run 'source ~/.bashrc' to use conda."

  echo ok.... yum groupinstall Development Tools
  yes | yum groupinstall -y "Development Tools"
  dnf group install "development-tools" # >Fedora44 dnf (v5 method)
  yes | dnf install -y util-linux-user

  echo ok... Ubuntu Installing LIBVIRT/KVM/VIRSH
  sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients bridge-utils virtinst libvirt-clients virt-manager
  sudo systemctl enable --now libvirtd
  sudo adduser $USER libvirt
  sudo adduser $USER kvm
  sudo apt install -y cockpit-packagekit cockpit-storaged cockpit-networkmanager cockpit-sosreport -y
  pacman -Syu --noconfirm $(pacman -Ssq '^cockpit') # archlinux equivelant of apt-get install cockpit*
  sudo ufw allow 9090/tcp
  sudo systemctl enable --now cockpit.socket
  for i in $(apt list | grep '^cockpit' | sed 's/\/.*//'); do
    echo $i
    apt-get install -y $i
  done
  #disable the annoying banner
  rm -f /etc/issue.d/cockpit.issue /etc/motd.d/cockpit

  echo ok... Rocky Installing LIBVIRT/KVM/VIRSH
  yes | dnf install -y util-linux-user qemu-kvm libvirt virt-install libvirt-client virt-manager cockpit
  systemctl enable --now libvirtd
  systemctl enable --now cockpit.socket
  usermod -aG libvirt root
  usermod -aG libvirt lmadmin
  virsh net-start default
  virsh net-autostart default
  dnf install -y cockpit-machines

  # UBUNTU 2604 TAKES TO LONG TO GET TO LOGIN SCREEN, DISABLED THIS HORRID BEHAVIOUR.
  sudo systemctl disable systemd-networkd-wait-online.service
  sudo systemctl mask systemd-networkd-wait-online.service

  # NOW THAT FNM/NPX/NODEJS AND METEOR FINISHED INSTALLING, ITS SAFE TO INSTALL FISH!!
  apt install -y fish

  # Install herdr (tmux on crack! with ctrl+b, and leader G has fuzzy finder)
  curl -fsSL https://herdr.dev/install.sh | sh

  # Allow VMWARE TOOLS to work with KUBUNTU 2404 and onwards to show /mnt/hgfs correctly
  mkdir /mnt/hgfs
  # sudo vmhgfs-fuse .host:/ /mnt/hgfs/ -o allow_other -o uid=1000

  # Now, lets install DOCKER CE (USING OFFICIAL DOCS)
  for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do sudo apt-get remove -y $pkg; done

  sudo apt-get -y install ca-certificates curl
  sudo install -y -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc
  # Add the repository to Apt sources:
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" |
    sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo systemctl enable --now docker

# Do the same for rocky AS WELL!
sudo dnf config-manager --add-repo https://download.docker.com/linux/rhel/docker-ce.repo
sudo dnf -y install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl --now enable docker
sudo usermod -a -G docker $(whoami)
sudo usermod -a -G docker lmadmin
sudo dnf -y bzip2         # For bzcat
sudo apt install -y bzip2 # For bzcat


  # Pip Installs for Flask Coding Projects
  yes | sudo apt install -y sqlite3
  pip3 install requests autopep8 flask flask_sqlalchemy flask_admin flask_cors wtforms flask_migrate flask_wtf flask_socketio flask_login virtualenv email_validator --break-system-packages

  #Install my plotly/dash stuff
  pip3 install plotly numpy pandas dash --break-system-packages

  #Install the best python3 repl command line i think. Latest python no worky on: setuptools-rust docker-compose
  pip3 install ipython --break-system-packages

  # The next thing is very common if you ANSIBLE from UB2204 to CONTROL a UB2404! The error
  # will be like: ModuleNotFoundError: No module named 'ansible.module_utils.six.moves', So we...:
  pip install --upgrade ansible

  # UB2404 KICKSTART NEEDS THIS TO ALLOW UNPRIV VSCODE TO WORK:
  sudo sysctl -w kernel.apparmor_restrict_unprivileged_unconfined=0
  sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0
  (
    crontab -l 2>/dev/null
    echo "# ALLOW UNPRIV VSCODE TO WORK:"
    echo "@reboot sudo sysctl -w kernel.apparmor_restrict_unprivileged_unconfined=0"
    echo "@reboot sysctl -w kernel.apparmor_restrict_unprivileged_userns=0"
  ) | crontab -

  # Fish Shell Disable Greeting
  printf '\n\nset fish_greeting ""' >>/etc/fish/config.fish
  chsh -s /usr/bin/fish
  echo "Step: run_build_development_environment completed successfully!"

  # SSH CLIENT: Ensure that RSA and ED25519 KEYS are existing FIRST
  gen_key_if_missing() {
    local key_path="$1"
    local key_type="$2"
    local extra_args="$3"
    if [ ! -f "$key_path" ] || [ ! -f "$key_path.pub" ]; then
      echo "[$key_type] keypair missing — generating..."
      mkdir -p "$HOME/.ssh"
      chmod 700 "$HOME/.ssh"
      ssh-keygen -t "$key_type" $extra_args -f "$key_path" -N "" <<<y >/dev/null 2>&1
      echo "Created:"
      echo "  $key_path"
      echo "  $key_path.pub"
    else
      echo "[$key_type] keypair already exists — skipping."
    fi
  }
  # RSA (4096-bit)
  gen_key_if_missing "$HOME/.ssh/id_rsa" "rsa" "-b 4096"
  # ED25519
  gen_key_if_missing "$HOME/.ssh/id_ed25519" "ed25519" ""

  # NOW SET UP THE SSH CLIENT CONFIG FOR * to always ACCEPT EVERYTHING
  SSH_DIR="$HOME/.ssh"
  CONFIG_FILE="$SSH_DIR/config"

  mkdir -p "$SSH_DIR"
  chmod 700 "$SSH_DIR"

  # The desired block
  read -r -d '' NEW_BLOCK <<'EOF'
Host *
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF

  # Make config if missing
  if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "$NEW_BLOCK" >"$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE"
    echo "Created new ~/.ssh/config with the required settings."
  #    exit 0
  fi

  # If a Host * block already exists, remove it safely
  if grep -qE '^[Hh]ost \*' "$CONFIG_FILE"; then
    # Remove any existing `Host *` block(s)
    # A block starts at "Host *" and ends before the next "Host " line or EOF
    awk -v repl="$NEW_BLOCK" '
        BEGIN {printed=0}
        /^[Hh]ost \*/ {
            if (!printed) {
                print repl
                printed=1
            }
            skip=1
            next
        }
        /^Host / { skip=0 }
        skip==0 { print }
    ' "$CONFIG_FILE" >"$CONFIG_FILE.tmp"

    mv "$CONFIG_FILE.tmp" "$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE"
    echo "Replaced existing Host * block."
  else
    # Append if no Host * block exists
    printf "\n%s\n" "$NEW_BLOCK" >>"$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE"
    echo "Added Host * block."
  fi

  # Setup SSHD PERFECTLY
  sed -i 's/^Include \(.*\)/#Include \1   ### DISABLED BY BLDU/' /etc/ssh/sshd_config
  cat <<EOF >>/etc/ssh/sshd_config
# @@ baselineUbContainer DOCKER SPECIFIC SECTION @@
PasswordAuthentication yes
PermitRootLogin yes
UsePAM no
UseDNS no
#NOTE UNCOMMENT THE BELOW IF YOU WANT VSCODE TO SSH IN (AND COMMENT THE ABOVE ORIGINAL)
#Subsystem sftp internal-sftp
# @@ END baselineUbContainer DOCKER SPECIFIC SECTION @@
EOF
  systemctl restart ssh
  new_password="P@ssw0rd"
  echo "root:$new_password" | chpasswd

  # DISABLE SSH WARNING FOR "THIS HOST CHANGED" and "THiS IS THE FIRST TIME TO CONNECT"
  SSH_CONFIG="$HOME/.ssh/config"
  # Create the .ssh directory if it doesn't exist
  mkdir -p "$HOME/.ssh" 2>/dev/null 1>/dev/null
  # Check if the config file exists, create it if not
  touch "$SSH_CONFIG"
  # Add the configuration if it doesn't already exist
  # if ! grep -q "Host 10.199.179.*" "$SSH_CONFIG"; then
  cat <<EOF >>"$SSH_CONFIG"
Host *
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF
  echo "Configuration added to $SSH_CONFIG"
  # Set appropriate permissions
  chmod 600 "$SSH_CONFIG"

  echo "Generating/SSH KEY..."
  # SSH key path
  ssh_key_path="$HOME/.ssh/id_rsa"
  # Generate SSH key if it doesn't exist
  if [ ! -f "$ssh_key_path" ]; then
    echo "Generating new SSH key..."
    ssh-keygen -t rsa -b 4096 -f "$ssh_key_path" -N ""
  else
    echo "SSH key already exists."
  fi

  echo "Adding NOPASSWD: to everyone in sudoers/sudoers.d"
  sed -i 's/ ALL$/ NOPASSWD: ALL/' /etc/sudoers
  sed -i 's/ ALL$/ NOPASSWD: ALL/' /etc/sudoers.d/*

  # To fix sudo -i from hanging on the host
  printf '\n # To fix sudo -i from hanging on the host. ;\nDefaults !fqdn\n\n' >>/etc/sudoers

  # archlinux needs open-vm tools service running...
  systemctl enable --now vmtoolsd.service

  # Add VMware Wkstn Host of /mnt/hgfs (since open-vm-tools and open-vm-tools-desktop didnt have it)
  # (crontab -l 2>/dev/null; echo "@reboot sudo vmhgfs-fuse .host:/ /mnt/hgfs/ -o allow_other -o uid=1000") | crontab -

  # Ensure that /etc/hosts has localhost IN IT AT THE TOP OF THE FILE
  HOSTS_FILE="/etc/hosts"
  TEMP_FILE="/tmp/hosts_temp"
  ESSENTIAL_ENTRIES=(
    "127.0.0.1\tlocalhost"
    "::1\tlocalhost ip6-localhost ip6-loopback"
    "fe00::0\tip6-localnet"
    "ff00::0\tip6-mcastprefix"
    "ff02::1\tip6-allnodes"
    "ff02::2\tip6-allrouters"
  )
  touch "$TEMP_FILE"
  for entry in "${ESSENTIAL_ENTRIES[@]}"; do
    echo -e "$entry" >>"$TEMP_FILE"
  done
  # Append existing entries from /etc/hosts, excluding the essential ones
  grep -vE "^(127\.0\.0\.1|::1|fe00::0|ff00::0|ff02::1|ff02::2)" "$HOSTS_FILE" >>"$TEMP_FILE"
  mv "$TEMP_FILE" "$HOSTS_FILE"
  chmod 777 /etc/hosts

  # bash script, for every username found in /home/*, chsh -s that user to fish as the default shell
  # Get the path to fish shell
  FISH_PATH=$(which fish)
  # Check if fish is in /etc/shells
  if ! grep -q "^$FISH_PATH$" /etc/shells; then
    echo "Adding $FISH_PATH to /etc/shells"
    echo "$FISH_PATH" >>/etc/shells
  fi

  # for every user in /home/* // Add them to the docker and lxd groups
  add_user_to_group() {
    local username="$1"
    local groupname="$2"
    if getent group "$groupname" >/dev/null; then
      if ! groups "$username" | grep -q "\b$groupname\b"; then
        usermod -aG "$groupname" "$username"
        echo "Added $username to $groupname group"
      else
        echo "$username is already in $groupname group"
      fi
    else
      echo "Group $groupname does not exist"
    fi
  }
  for USER_HOME in /home/*; do
    USERNAME=$(basename "$USER_HOME")
    if [ -d "$USER_HOME" ]; then
      echo "Processing user: $USERNAME"
      # Add user to docker group
      add_user_to_group "$USERNAME" "docker"
      # Add user to lxd group
      add_user_to_group "$USERNAME" "lxd"
      echo "-------------------"
    fi
  done

  # Add rules to iptables (ubuntu) to accept forwarding traffic for our containers subnet to the internet. Cloud servers and Ubuntu do not save iptables rules by default on reboot.
  echo iptables-persistent iptables-persistent/autosave_v4 boolean true | sudo debconf-set-selections
  echo iptables-persistent iptables-persistent/autosave_v6 boolean true | sudo debconf-set-selections
  sudo apt install -y iptables-persistent
  sudo netfilter-persistent save
  sudo iptables -A FORWARD -i lxdbr0 -j ACCEPT
  sudo iptables -A FORWARD -o lxdbr0 -j ACCEPT
  sudo sysctl -w net.ipv4.ip_forward=1
  sudo netfilter-persistent save

  # Add all the alias'es I like to use
  printf '\n# My cargo and git aliases... \nalias r "cargo run"\n' >>/etc/fish/config.fish
  printf 'alias gs "git status"\n' >>/etc/fish/config.fish
  printf 'alias gl "git log"\n' >>/etc/fish/config.fish
  printf 'alias gd "git diff"\n' >>/etc/fish/config.fish
  printf 'alias gb "git branch -a"\n' >>/etc/fish/config.fish
  printf 'alias r "cargo run"\n' >>/etc/fish/config.fish
  printf 'alias xclip "xclip -selection clipboard"\n' >>/etc/fish/config.fish

  printf '\n# My cargo and git aliases... \nalias r="cargo run"\n' >>/etc/bash.bashrc
  printf 'alias gs="git status"\n' >>/etc/bash.bashrc
  printf 'alias gl="git log"\n' >>/etc/bash.bashrc
  printf 'alias gd="git diff"\n' >>/etc/bash.bashrc
  printf 'alias gb="git branch -a"\n' >>/etc/bash.bashrc
  printf 'alias r="cargo run"\n' >>/etc/bash.bashrc
  printf 'alias xclip="xclip -selection clipboard"\n' >>/etc/bash.bashrc

  # Cool ansi colors trick to see readme.md
  cat >>/etc/bash.bashrc <<'EOF'
lessmd() {
    pandoc -f markdown -t ansi "$1" | less -R
}
EOF

  cat >>/etc/fish/config.fish <<'EOF'
function lessmd
    pandoc -f markdown -t ansi $argv[1] | less -R
end
EOF

  echo "@@ INSTALLING GHOSTTY WITH MY CONFIGSSSSSSSSSSSSSsssssssssssss..."
  apt install -y ghostty
  yes | paru -Sy ghostty
  mkdir -p ~/.config/ghostty/
  echo "
# MY GHOSTTY CONFIG FILE
# WORKED FOR GHOSTTY (on MACOS + WSL2/Ub2604!)
# On Linux save to your Ghostty config (~/.config/ghostty/config.ghostty)
# SCROLLBAR ON Ub2604 RUN: gsettings set org.gnome.desktop.interface overlay-scrolling false


#Mikes Favorite Font
#font-family = Droid Sans Mono
#MY Favorite Font!!! Supports the != instead of weird glyph version.
font-family = Hack Nerd Font Mono
font-size = 18

# Make the icon a block (All 3 of these lines are necessary)!
shell-integration-features = no-title,no-cursor
cursor-style-blink = false
cursor-style = block

# Make it so that I can toggle ghostty
# TODO: It works but not full screen to move the mac bar, iterm seems to do it.
#keybind = global:cmd+;=toggle_quick_terminal
keybind = global:cmd+:=toggle_quick_terminal
quick-terminal-position = top
quick-terminal-size = 100%
background-opacity = 0.98
window-padding-x = 6
window-padding-y = 6

# Idk what this is
#macos-titlebar-style = hidden


# Make it match terminator ctrl+shift+o / ctrl+shift+e
keybind = ctrl+shift+o=new_split:down
keybind = ctrl+shift+e=new_split:right

# make alt up / alt down / alt left / alt right in ghostty be like terminator to move to top pane or right pane etc
keybind = alt+up=goto_split:top
keybind = alt+down=goto_split:bottom
keybind = alt+left=goto_split:left
keybind = alt+right=goto_split:right

# ghostty always show right side scrollbar WORKS ON LINUX VIA:
scrollbar = system

# start ghostty always maximized
maximize = true

# make sure the annoying popup of 340x708 doesnt show up on WSL when you cat a main.rs
resize-overlay = never
" >~/.config/ghostty/config.ghostty
  for i in $(ls /home/); do
    mkdir -p /home/$i/.config/ghostty 2>/dev/null
    cp -r ~/.config/ghostty/ /home/$i/
    chown -R $i:$i /home/$i/.config/ghostty
  done



















































  ################################################################################
  ################################################################################
  ################################################################################
  ########## Beginning of the lazyvim+rustEnvironment install section!!! #########
  ################################################################################
  ################################################################################
  ################################################################################

  # Description:
  # This script is for installing Rust on Linux USING BASH + sudo(lmadm)
  # RUN IT ONCE AS root, and it will auto copy RUST + NVIM
  # BUT... (without the sourcing .cargo/env.fish part)
  echo "
***********************************************************
THIS WILL INSTALL RUST ENVIRONMENT FIRST, AND THEN LAZYVIM!
***********************************************************
NOTE:
...THIS IS BECAUSE LAZYVIM USES cc + ~/.cargo+ ~/.rustup
...that way the telescope fzf .so files are working first 
...BEFORE doing a cargo for this stuff, Thus please always
"
  # Note: cc is required, this is because...I learned that telescope
  # compiles ".so" files into ~/.local/share/nvim/site/parser
  # Thus, in order to have nvim+treesitte YOU MUST INSTALL RUST and
  # have the .cargo/.rustup dirs in theory for rust-analyzer.

  # @@ Install pre-requiresite apps from internet repos
  echo "@@ Installing Development Tools / build-essential from os repos ..."
  echo -e "\e[32mUSING INTERNET pre-reqs from REPOs (apt/dnf)... (not centos7)\e[0m"
  sudo apt-get update
  sudo dnf -y update
  sudo dnf -y install epel-release
  sudo dnf -y update
  sudo dnf -y groupinstall "Development Tools"
  packages=(
    build-essential fzf fd-find bat ripgrep zoxide git curl unzip jq
    luajit libluajit-5.1-dev fd-find luajit-devel
    pkg-config libssl-dev python3-pip nfs-utils libnfs-utils
  )
  for package in "${packages[@]}"; do
    echo "Installing $package..."
    apt install -y $package
    dnf install -y $package
  done

  # @@ Install fzf isnt in the repo (i.e. rocky96)...
  git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf
  ~/.fzf/install
  [ -f ~/.fzf.bash ] && source ~/.fzf.bash

  # @@ Install Rustup
  echo "@@ BLOWING AWAY YOUR OLD Rustup (.cargo and .rustup)..."
  cd ~
  rm -rf .cargo/ .rustup/
  echo "@@ Installing Rustup..."
  rm -f ./sh.rustup.rs_install.sh
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs >sh.rustup.rs_install.sh
  sleep 2 # To be nice to the CDN
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
  . "$HOME/.cargo/env"           # For sh/bash/zsh/ash/dash/pdksh
  source "$HOME/.cargo/env.fish" # For fish
  source $HOME/.cargo/env 2>/dev/null 1>/dev/null

  echo "@@ Updating Rustup to latest, adding components..."
  rustup update # To Update Rustup Compiler to latest version
  rustup component add rust-analyzer rustfmt clippy rust-src

  echo "@@ Installing the DIOXUS CLI..."
  echo "INSTALLING dioxus / dx cli..."
  curl -sSL https://dioxus.dev/install.sh | bash
  rustup toolchain install stable
  rustup target add wasm32-unknown-unknown

  echo "@@ Adding the... musl... SO YOU CAN DO THIS if you wanted to:
  rustup target add x86_64-unknown-linux-musl # to remove glibc dependency!!!
    cargo build --release --target x86_64-unknown-linux-musl
  "
  rustup target add x86_64-unknown-linux-musl # to remove glibc dependency!!!
  # Added these libraries to allow building dioxus gui apps (This worked to make a dx via WSL YEAHHH!!!)
  apt install -y libgtk-3-dev libsoup2.4-dev build-essential pkg-config libwebkit2gtk-4.1-dev libxdo-dev

  echo "@@ Installing Cargo Crates (justfile, eza, cargo-cache -a will CLEAN UP A GIG OF CACHE)..."
  # for i in `echo just bacon cargo-edit cargo-tree cargo-audit cargo-machete cargo-update cargo-make cargo-geiger ripgrep fd-find eza zoxide starship delta tokei dust bat git-cliff onefetch cargo-binstall` ;

  # Compiling method (disabled, but this is much safer then using github)
  # for i in $(echo just bacon ripgrep fd-find eza zoxide starship delta tokei dust bat git-cliff onefetch cargo-binstall cargo-cache trunk); do
  #   echo installing cargo crate $i...
  #   cargo install $i 2>/dev/null
  # done

  cargo install cargo-binstall
  # Use Github to get the raw binaries and just trust whatever someone else compiled
  for i in just bacon ripgrep fd-find eza zoxide starship delta tokei dust bat git-cliff onefetch cargo-cache trunk cargo-edit; do
    echo "Installing $i..."
    cargo binstall -y "$i"
  done

  echo -e "\e[32mRUST INSTALL COMPLETE!!! NOW... Installing Neovim (LazyVim base)...\e[0m"
  echo -e "\e[32mRUST INSTALL COMPLETE!!! NOW... Installing Neovim (LazyVim base)...\e[0m"
  echo -e "\e[32mRUST INSTALL COMPLETE!!! NOW... Installing Neovim (LazyVim base)...\e[0m"
  timestamp=$(date +"%Y%m%d%H%M%S")
  rm -f nvim.appimage
  curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.appimage
  curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-arm64.appimage
  chmod 777 nvim-linux-x86_64.appimage
  OLDNVIM=$(which nvim)
  sudo mv "$OLDNVIM" "$OLDNVIM"_"$timestamp" 2>/dev/null
  sudo mv /usr/bin/nvim /usr/bin/nvim_"$timestamp" 2>/dev/null
  sudo mv /bin/nvim /bin/nvim_"$timestamp" 2>/dev/null
  sudo cp nvim-linux-x86_64.appimage /bin/ 2>/dev/null
  sudo mv /bin/nvim-linux-x86_64.appimage /bin/nvim
  sudo chmod 777 /bin/nvim
  sudo ln -s /bin/nvim /bin/n

  echo -e "\e[32mClearing old LazyVim config...\e[0m"
  if [ -d "$HOME/.config/nvim" ]; then
    mv "$HOME/.config/nvim" "$HOME/.config/nvim.$timestamp"
  fi
  if [ -d "$HOME/.local/share/nvim" ]; then
    mv "$HOME/.local/share/nvim" "$HOME/.local/share/nvim.$timestamp"
  fi

  echo -e "\e[32mInstalling LazyVim starter config...\e[0m"
  git clone https://github.com/LazyVim/starter "$HOME/.config/nvim"
  rm -rf "$HOME/.config/nvim/.git"

  echo RUNNING MASON INSTALLER PER THEIR GUIDE...
  echo "

-- This is so that we can get MasonInstall instead of just Mason
require(\"mason\").setup()
" >>"$HOME/.config/nvim/init.lua"

  echo INSTALLING MY FAVORITE CargoRun Addon
  folder="$HOME/.config/nvim/lua/plugins"
  file="$folder/cargoMINE.lua"
  mkdir -p "$folder"
  cat >"$file" <<'EOF'
-- I THINK THIS ADDED the :CargoRun which makes a popup in nvim
-- THEN YOU JUST SAVE THIS AS A NEW FILE IN ~/.config/nvim/lua/plugins/cargoMINE.lua
-- THEN YOU REOPEN NVIM, then just run :CargoRun on a main.rs file i guess
-- BY THE WAY THIS IS SOOO AWESOME BECAUSE IT AUTOSAVES!!!! OMG COOL!!
return {
    {
        "nwiizo/cargo.nvim",
        build = "cargo build --release",
        config = function()
            require("cargo").setup({
                float_window = true,
                window_width = 0.8,
                window_height = 0.8,
                border = "rounded",
                auto_close = true,
                close_timeout = 5000,
            })
        end,
        ft = { "rust" },
        cmd = {
            "CargoBench",
            "CargoBuild",
            "CargoClean",
            "CargoDoc",
            "CargoNew",
            "CargoRun",
            "CargoRunTerm",
            "CargoTest",
            "CargoUpdate",
            "CargoCheck",
            "CargoClippy",
            "CargoAdd",
            "CargoRemove",
            "CargoFmt",
            "CargoFix",
        },
    },
}
EOF
  pushd .
  cd ~/.local/share/nvim/lazy/cargo.nvim
  cargo build --release
  popd

  echo "INSTALL MY EXTRA PLUGINS I WANTED VIA MASONINSTALL CLI... (launch nvim once, sed the setup() into the plugins, and the next time you launch AFTER this script it installs rust extras)"
  awk '
/{[ ]*import[ ]*=[ ]*"plugins"[ ]*}/ {
  print "    { import = \"lazyvim.plugins.extras.lang.rust\" },"
  print "    { import = \"lazyvim.plugins.extras.editor.telescope\" },"
}
{ print }
' ~/.config/nvim/lua/config/lazy.lua >/tmp/lazy.lua && mv /tmp/lazy.lua ~/.config/nvim/lua/config/lazy.lua

  jq '.extras += ["lazyvim.plugins.extras.lang.rust", "lazyvim.plugins.extras.editor.telescope"]' \
    ~/.config/nvim/lazyvim.json >/tmp/lazyvim.json &&
    mv /tmp/lazyvim.json ~/.config/nvim/lazyvim.json

  echo 'OK INSTALL COMPLETE
To Debug Rust, Be sure to install or confirm: 
(Normal Plugins) i >>
rust-analyzer
rustfmt    <--- obe, but gives io::std::stdin() method
(Extra Plugins) x >> 
lang.rust  <-- for rust basic
test.core  <-- for debug
OK PRESS ANY BUTTON TO CONTINUE!!
'

  # Autosave : This is my Auto-save Automatically every 1 second!!! I PUT THIS IN DISABLED B/C IT AUTOFORMATS ON SAVE WHICH IS ANNOYING
  cat >>"$HOME/.config/nvim/init.lua_DISABLEDTHIS" <<'EOF'

-- Auto-save all modified buffers every 1 second
local timer = vim.loop.new_timer()
timer:start(
  1000,
  1000,
  vim.schedule_wrap(function()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf)
        and vim.api.nvim_buf_get_option(buf, "modifiable")
        and vim.api.nvim_buf_get_option(buf, "modified")
      then
        vim.api.nvim_buf_call(buf, function()
          vim.cmd("silent! write")
        end)
      end
    end
  end)
)
EOF

  # Tabout.nvim --- MINE, THIS lets you press <TAB> inside of a double quote in rust, and it will get out of the "); <--- to go here!! FREAKING COOL
  cat >"$HOME/.config/nvim/lua/plugins/taboutMINE.lua" <<'EOF'
-- Tabout.nvim: MINE --- Lua code SO THAT I CAN JUST PRESS TAB TO AUTO GO TO THE END OF THE LINE
return {
  {
    'abecodes/tabout.nvim',
    lazy = false,
    config = function()
      require('tabout').setup {
        tabkey = '<Tab>', -- key to trigger tabout, set to an empty string to disable
        backwards_tabkey = '<S-Tab>', -- key to trigger backwards tabout, set to an empty string to disable
        act_as_tab = true, -- shift content if tab out is not possible
        act_as_shift_tab = false, -- reverse shift content if tab out is not possible (if your keyboard/terminal supports <S-Tab>)
        default_tab = '<C-t>', -- shift default action (only at the beginning of a line, otherwise <TAB> is used)
        default_shift_tab = '<C-d>', -- reverse shift default action,
        enable_backwards = true, -- well ...
        completion = false, -- if the tabkey is used in a completion pum
        tabouts = {
          { open = "'", close = "'" },
          { open = '"', close = '"' },
          { open = '`', close = '`' },
          { open = '(', close = ')' },
          { open = '[', close = ']' },
          { open = '{', close = '}' }
        },
        ignore_beginning = true, --[[ if the cursor is at the beginning of a filled element it will rather tab out than shift the content ]]
        exclude = {} -- tabout will ignore these filetypes
      }
    end,
    dependencies = { -- These are optional
      "nvim-treesitter/nvim-treesitter",
      "L3MON4D3/LuaSnip",
      "hrsh7th/nvim-cmp"
    },
    opt = true,  -- Set this to true if the plugin is optional
    event = 'InsertCharPre', -- Set the event to 'InsertCharPre' for better compatibility
    priority = 1000,
  },
  {
    "L3MON4D3/LuaSnip",
    keys = function()
      -- Disable default tab keybinding in LuaSnip
      return {}
    end,
  },
}
EOF

  # orgmodeMINE --- MINE, Colorizes the orgmode, and autoexpands it by default!
  cat >"$HOME/.config/nvim/lua/plugins/orgmodeMINE.lua" <<'EOF'
-- orgmodeMINE: This will colorize the org files, and also auto-expand all bullets by default!!!
return {
  {
    "nvim-orgmode/orgmode",
    ft = { "org" },
    config = function()
      require("orgmode").setup({
        org_startup_folded = false,
      })
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "org",
        callback = function()
          vim.cmd("normal! zR")
        end,
      })
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, { "org" })
      opts.highlight = opts.highlight or {}
      opts.highlight.additional_vim_regex_highlighting = opts.highlight.additional_vim_regex_highlighting or {}
      opts.highlight.additional_vim_regex_highlighting.org = true
    end,
  },
}
EOF

  echo -e "\x1b[34mMaking spacebar+r do ((SAVE&&CargoRun)) !!!!!!!!!!!!!!\x1b[0m]"
  #printf '%s\n' 'vim.keymap.set("n", "<leader>r", function() Snacks.terminal({"cargo", "run"}, { cwd = vim.fn.getcwd(), auto_close = false }) end, { desc = "cargo run" })' >> ~/.config/nvim/lua/config/keymaps.lua  # <---- this is WITHOUT SAVING

  #THIS IS WITH SAVING THEN "CargoRun" AND WRITE ALL :wa
  # PS: If you only want the current file saved instead of every buffer, replace vim.cmd("wa") with vim.cmd("update"), which writes only when the buffer has changes.
  printf '%s\n' 'vim.keymap.set("n", "<leader>r", function() vim.cmd("wa") Snacks.terminal({"cargo", "run"}, { cwd = vim.fn.getcwd(), auto_close = false }) end, { desc = "@@@ save all and cargo run" })' >>~/.config/nvim/lua/config/keymaps.lua

  echo "INSTALL MY NORMAL PLUGINS I WANTED VIA MASONINSTALL CLI..."
  nvim --headless -c "MasonInstall rust-analyzer" -c "qall"
  nvim --headless -c "MasonInstall rustfmt" -c "qall"
  nvim --headless -c "MasonInstall codelldb" -c "qall"
  # nvim --headless -c "MasonInstall cpptools" -c "qall"
  nvim --headless -c "MasonInstall crates.nvim" -c "qall"
  nvim --headless -c "MasonInstall rustaceanvim" -c "qall"

  sleep 2
  pushd .
  cd /tmp
  cargo new nvim-test01
  cd nvim-test01
  nvim src/main.rs # dummy filename to ensure any downloads are needed?
  cd ..
  rm -rf nvim-test01
  popd

  echo "COPY ROOT's rustup + lazyvim to /home/* every user!!!!!!!!!!!!!!!!!!!!!!!!!!!! + CHOWN"
  for i in $(ls /home/); do
    echo $i
    cp -rpv ~/.cache/ ~/.cargo/ ~/.config/ ~/.fzf ~/.fzf.bash ~/.local/ ~/.rustup /home/$i
    chown -R $i:$i /home/$i
  done

  echo "LAZYVIM INSTALL COMPLETE: No need to relaunch nvim!"
  echo "RUST INSTALL COMPLETE: Open a fresh new terminal and it should be in fish or bash!"
  echo "ALSO: USE bash to source ~/.cargo/env FIRST, then fish will automatically get it!!!"
  echo "ALSO: P.S., You should cd into the rust project with a Cargo.toml, and do cargo build, so you get those deps into your ~/.cargo and ~/.rustup folder to portabilize the environment if you need to compile somewhere else!"

  echo "
...
...
...

######################################################

AT THIS POINT YOU RAN the INSTALLSCRIPT as root FIRST AND THEN: cp -rpv /root/.cargo /root/.rustup /root/.config /root/.fzf /root/.fzf.bash /root/.local     /home/lmadmin ; chown -R lmadmin:lmadmin /home/lmadmin ; THEN ADD CARGO TO ENV!!! #or /home/whoever
AT THIS POINT YOU RAN the INSTALLSCRIPT as root FIRST AND THEN: cp -rpv /root/.cargo /root/.rustup /root/.config /root/.fzf /root/.fzf.bash /root/.local     /home/lmadmin ; chown -R lmadmin:lmadmin /home/lmadmin ; THEN ADD CARGO TO ENV!!! #or /home/whoever
AT THIS POINT YOU RAN the INSTALLSCRIPT as root FIRST AND THEN: cp -rpv /root/.cargo /root/.rustup /root/.config /root/.fzf /root/.fzf.bash /root/.local     /home/lmadmin ; chown -R lmadmin:lmadmin /home/lmadmin ; THEN ADD CARGO TO ENV!!! #or /home/whoever

NOW#0: IMPORTANT CHECK FOR NVIM:
1. Launch nvim . >> spacebar+spacebar >> it will show blank no files >> now quit NVIM
2. NOW YOU MUST COMPLETELY LOGGING OUT OF THE SSH SESSION (ctrl+d many times).
3. Open nvim again >> spacebar+spacebar >> it will work with fzf!!!

NOW#1: To get additional modules from Cargo.toml in namar/souj cd into those dirs, and YOU MUST DO ----> cargo build <----- THIS WAY IT GETS ALL HIS FEATURES/DERIVES

NOW#2: To backup NVIM+RUST (SAME FILE FOR LMADMIN/ROOT **no need to RUN TWICE, just cp to lmadmin and chown!), use: 
cd ~
tar cvfpz lazyvim_v0.13.X_HOMEPROFILE_with_rust_baseline.tar.gz ./nvim-linux-x86_64.appimage ./.config/nvim/ ./.local/share/nvim ./.local/state/nvim ./.cache/nvim/ ./.fzf/ ./.fzf.bash/ ./.fzf.fish/ ./.cargo/ ./.rustup/ 

NOW#3: Then backup to your nas, I guess (WITH THE APPIMAGE) with 2 SCPs:
scp nvim-linux-x86_64.appimage root@192.168.0.99:/mnt/nas.ln/software/Nvim/lazyvim_0.13.X_rocky10/
scp lazyvim_v0.13.X_HOMEPROFILE_with_rust_baseline.tar.gz  root@192.168.0.99:/mnt/nas.ln/software/Nvim/lazyvim_0.13.X_rocky10/

NOW#4: 
On Dest, install dev tools:
sudo apt-get update -y && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends build-essential gcc g++ make cmake ninja-build pkg-config libc6-dev
sudo pacman -Syu --noconfirm --needed base-devel gcc clang make cmake ninja pkgconf
sudo dnf group install -y "Development Tools" && sudo dnf install -y gcc gcc-c++ clang make cmake ninja-build pkgconf-pkg-config glibc-devel kernel-headers
... THEN, untar it to -C ~, and copy nvim.appimage to /bin as nvim/n/vi/vim and bak to vi.old/vim.old.

# Now neovim0.13 has multicursor:  Q or Alt+Click ; AND ALSO: zq* = Ctrl+D_vscode!!!
######################################################

Script complete.
"

  ################################################################
  ################################################################
  ################################################################
  ###############End of the lazyvim+RUSTENVIRONMENT section!!!####################
  ################################################################
  ################################################################
  ################################################################




















































  # extra bldub for vi workaround...
  cp /usr/bin/vi /usr/bin/vi.orig
  cp /usr/bin/vim /usr/bin/vim.orig
  cp /usr/bin/nvim /usr/bin/n
  cp /usr/bin/nvim /usr/bin/vi
  cp /usr/bin/nvim /usr/bin/vim

  # ensure that the system fish config has 'lxc' aliased to 'sudo lxc' and the same for 'sudo docker
  printf 'alias lxc "sudo lxc"\n' >>/etc/fish/config.fish
  printf 'alias lxcl "sudo lxc list -c nst4sS"\n' >>/etc/fish/config.fish #This is a nice shorthand!
  printf 'alias docker "sudo docker"\n' >>/etc/fish/config.fish
  # printf 'echo PS Grepping for lxc running containers...\n' >> /etc/fish/config.fish
  printf 'ps -efawww|grep -i "lxc mon" | sed "s/.*containers /FOUND container running: /" | grep -v " grep "\n' >>/etc/fish/config.fish

  # Add Shortcuts to desktop
  for i in /home/*; do
    echo $i
    pushd .
    cd $i/Desktop
    for app in brave terminator kate code; do
      locate -i $app | grep "${app}\.desktop$" | sort | tail -n 1 | xargs ln -s
    done
    popd
  done

  # SET THE FISH PROMPT TO A NONSTANDARD SO I KNOW IM SSHd into it, non default
  # Function to generate a random, readable color
  generate_readable_color() {
    local colors=("red" "green" "yellow" "blue" "magenta" "cyan" "white")
    echo "${colors[$RANDOM % ${#colors[@]}]}"
  }

  # Function to create or update Fish config with a random color
  update_fish_config() {
    local config_dir="$1/.config/fish"
    local config_file="$config_dir/config.fish"
    # Generate random colors
    local user_color=$(generate_readable_color)
    local host_color=$(generate_readable_color)
    local pwd_color=$(generate_readable_color)
    local prompt_color=$(generate_readable_color)
    # Create config directory if it doesn't exist
    mkdir -p "$config_dir"
    # Backup existing config if it exists
    if [ -f "$config_file" ]; then
      cp "$config_file" "${config_file}.backup"
    fi
    # Write new Fish configuration
    cat <<EOF >"$config_file"
function fish_prompt
    set_color --bold $user_color
    echo -n (whoami)
    set_color normal
    echo -n "@"
    set_color --bold $host_color
    echo -n (hostname)
    set_color normal
    echo -n ":"
    set_color --bold $pwd_color
    echo -n (prompt_pwd)
    set_color --bold $prompt_color
    echo -n " > "
    set_color normal
end
EOF
    echo "Updated Fish config for $(basename "$1") with random colors"
  }

  # Update root's Fish config
  update_fish_config "/root"
  # Update Fish config for all users with a home directory
  for user_home in /home/*; do
    if [ -d "$user_home" ]; then
      update_fish_config "$user_home"
    fi
  done
  echo "Fish configuration update complete with random colors for each user."

  # INSTALL RUST!!!!!!!!!!!!!!
  # First Install Rust!!!
  # curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
  # source $HOME/.cargo/env 2>/dev/null 1>/dev/null
  # Next Update and pre-reqs!!!
  # rustup update # To Update Rustup Compiler to latest version
  # cargo install cargo-watch # Can't live without this "watchexec" alternative!
  # cargo install bacon
  # cargo install rustlings
  # cargo install clippy
  # cargo install just
  # echo "Ok Done! Open a fresh new terminal and it should be in fish or bash!"

  # FINALLY Loop through all directories in /home, set to FISH, AND CHOWN FIX ANY BUGS
  FISH_PATH="$(which fish)"
  for USER_HOME in /home/*; do
    # Get the username from the directory name
    USERNAME=$(basename "$USER_HOME")
    # Check if it's a directory and not a file
    if [ -d "$USER_HOME" ]; then
      echo "Changing default shell to fish for user: $USERNAME"
      chsh -s "$FISH_PATH" "$USERNAME"
      chown -R $USERNAME:$USERNAME /home/$USERNAME
    fi
  done
  sed -i 's/set fish_greeting ""alias lxc "sudo lxc"/set fish_greeting ""/' /etc/fish/config.fish
  echo "" >>/etc/fish/config.fish

  updatedb &

  echo "FIXING NGINX TO MAKE SURE IT DOESNT START AND ANNOYINGLY USE PORT 80!!!"
  systemctl disable --now nginx

  echo "Disabling selinux for dev stuff..."
  # 1. Forcefully drop into Permissive mode immediately (no reboot required)
  sudo setenforce 0
  # 2. Modify the configuration file to keep it permanently disabled on next boot
  if [ -f /etc/selinux/config ]; then
    sudo sed -i 's/^SELINUX=.*/SELINUX=disabled/g' /etc/selinux/config
  elif [ -f /etc/sysconfig/selinux ]; then
    sudo sed -i 's/^SELINUX=.*/SELINUX=disabled/g' /etc/sysconfig/selinux
  fi
  # 3. Output completion confirmation
  echo -e "\n\e[1;32m[SUCCESS]\e[0m SELinux has been forcefully set to Permissive mode in memory and disabled permanently in the config file!"

  echo "Disabling firewall for dev stuff..."
  systemctl disable --now firewalld
  ufw disable
  # 1. Stop and completely lock down the management services
  sudo ufw disable
  sudo systemctl disable --now firewalld ufw nftables iptables 2>/dev/null
  sudo systemctl mask firewalld ufw nftables iptables 2>/dev/null
  # 2. Flush all remaining kernel rules (The ultimate reset)
  sudo iptables -F
  sudo iptables -X
  sudo iptables -P INPUT ACCEPT
  sudo iptables -P FORWARD ACCEPT
  sudo iptables -P OUTPUT ACCEPT
  # 3. Flush nftables rules if present
  sudo nft flush ruleset 2>/dev/null

  echo "Script complete. Build Development Environment is now ready!"

} # END OF run_build_development_environment

run_build_docker_ub2404_baseline() {
  echo "Building the docker container for ub2404 VIA INTERNET and tagging it..."

  echo "Now lets build a docker ubuntu template to use for our testing..."
  bash_command="echo hiiiiiiiiiiiii ; ls -l /"
  docker rm -f baselineUbContainer
  docker run --name baselineUbContainer -h baselineUbContainer -dit ubuntu:latest
  docker exec -it baselineUbContainer bash -c "$bash_command"

  echo "At this point baselineUbContainer is running, can echo to the screen and ls -l /; worked ok! Lets now launch the master script."
  baselineUbContainer_baseline_cmd='
#############################
#Install all Baseline Apps
#############################
export DEBIAN_FRONTEND=noninteractive
export ACCEPT_EULA="y"

apt update
yes | unminimize            # For `man curl` to work correctly

# THESE ARE PACKAGES ONLY FOR THE CONTAINER NOT THE FULL HOST!!!!
# THESE ARE PACKAGES ONLY FOR THE CONTAINER NOT THE FULL HOST!!!!
# THESE ARE PACKAGES ONLY FOR THE CONTAINER NOT THE FULL HOST!!!!
# Note "7zip" package is only in UB2404, not ub2004. Same for mlocate3=>locate
packages=(
  7zip lsof byobu curl cifs-utils fish glances htop inetutils-ftp 
  inetutils-traceroute inetutils-telnet iputils-arping iputils-ping 
  iputils-tracepath locate net-tools nfs-common nmap man-db 
  openssh-client-ssh1 openssh-client openssh-server procps python3-pip 
  p7zip p7zip-full p7zip-rar python3-virtualenv samba smbclient tcpdump 
  ufw vim wget unzip git ssh whois iotop nethogs python-is-python3 sudo 
  pandoc ghostty clang
) # THESE ARE PACKAGES ONLY FOR THE CONTAINER NOT THE FULL HOST!!!!
# THESE ARE PACKAGES ONLY FOR THE CONTAINER NOT THE FULL HOST!!!!
# THESE ARE PACKAGES ONLY FOR THE CONTAINER NOT THE FULL HOST!!!!
# THESE ARE PACKAGES ONLY FOR THE CONTAINER NOT THE FULL HOST!!!!

for package in "${packages[@]}"; do
  apt install -y "$package"
  dnf install -y "$package"
done

apt-get install -y --no-install-recommends systemd systemd-sysv dbus dbus-user-session

#############################
#Setup the sshd/rc files...
#############################
cat <<EOF >> /etc/ssh/sshd_config
# @@ baselineUbContainer DOCKER SPECIFIC SECTION @@
PasswordAuthentication yes
PermitRootLogin yes
UsePAM no
UseDNS no
#NOTE UNCOMMENT THE BELOW IF YOU WANT VSCODE TO SSH IN (AND COMMENT THE ABOVE ORIGINAL)
#Subsystem sftp internal-sftp
# @@ END baselineUbContainer DOCKER SPECIFIC SECTION @@
EOF

mkdir -p /run/sshd
cat <<EOF >> /root/.bashrc
pkill sshd &>/dev/null
/usr/sbin/sshd -D &>/dev/null &
EOF

mkdir -p /root/.config/fish/
touch /root/.config/fish/config.fish
cat <<EOF >> /root/.config/fish/config.fish
echo "This is UB2404.... and httpserver is built in (non-pip)...: python3 -m http.server"
echo "...you dont need to pip install it"
EOF

cat <<EOF >> /etc/bash.bashrc
#MY WELCOME SCREEN
#echo "This is UB2404.... and httpserver is built in (non-pip)...: python3 -m http.server"
#echo "NOTE: Restarting /usr/sbin/sshd -D (which requires /run/sshd to exist)..."

export HISTSIZE=9999999
sh -c "pkill sshd &>/dev/null"     &
mkdir /run/sshd &>/dev/null    
sh -c "/usr/sbin/sshd -D &>/dev/null"     &

#echo "Todo goals for this container... how to do mount -t nfs blah... it didnt work with TrueNAS Scale"
EOF

#############################
#Final tweaks...
#############################
# Set the new password
new_password="P@ssw0rd"
# Use chpasswd to change the root password
echo "root:$new_password" | chpasswd


mkdir /run/sshd &>/dev/null    
#chsh -s /usr/bin/fish &>/dev/null   # Commented out so that I can SCP into docker.

exit
'

  docker exec -it baselineUbContainer bash -c "$baselineUbContainer_baseline_cmd"

  echo "OK so now we basically are going to...
docker commit ub01
docker images (to get the new id, example is  eeb1301ee626)
docker tag eeb1301ee626 ub2404  (to tag it)
"
  CONTAINER_NAME='baselineUbContainer'
  NEW_IMAGE_NAME="ub2404"

  echo "Ensuring container $CONTAINER_NAME is running..."
  docker start $CONTAINER_NAME

  echo "Committing changes from $CONTAINER_NAME to new image $NEW_IMAGE_NAME:latest..."
  docker commit $CONTAINER_NAME $NEW_IMAGE_NAME:latest

  echo "Listing new image..."
  docker images | grep $NEW_IMAGE_NAME

  # I DECIDED TO LEAVE THIS SO THAT I CAN DEBUG THE BASELINE LATER
  echo "Removing the original template... baselineUbContainer"
  docker rm -f baselineUbContainer

  echo "FIXING DOCKER SO THAT IT DIDNT BREAK LXC!!!!!!!!!!!!!!!!"
  # Add rules to iptables (ubuntu) to accept forwarding traffic for our containers subnet to the internet. Cloud servers and Ubuntu do not save iptables rules by default on reboot.
  echo iptables-persistent iptables-persistent/autosave_v4 boolean true | sudo debconf-set-selections
  echo iptables-persistent iptables-persistent/autosave_v6 boolean true | sudo debconf-set-selections
  sudo apt install -y iptables-persistent
  sudo netfilter-persistent save
  sudo iptables -A FORWARD -i lxdbr0 -j ACCEPT
  sudo iptables -A FORWARD -o lxdbr0 -j ACCEPT
  sudo sysctl -w net.ipv4.ip_forward=1
  sudo netfilter-persistent save

  echo "Setup of baselineUbContainer BASELINE CONTAINER of root/P@ is... complete!"
  echo "Step: run_build_docker_ub2404_baseline completed successfully!"

} # END OF  run_build_docker_ub2404_baseline

# #TODO need to have ability for 3 more etc read -p, and use num_ubuntu_containers everywhere
run_launch_3_ubuntu_containers() {
  echo "Removing ub01/ub02/ub03 and launching 3 new ones!"

  echo "Ok starting ub01/ub02/ub03 from the new container image called $NEW_IMAGE_NAME..."

  # Number of containers to start
  num_ubuntu_containers=3
  # Image name to use
  image_name="ub2404"
  # Hostname prefix
  hostname_prefix="ub"

  # SETUP MYYYYYYY Make a dev_network
  docker network create --subnet=172.16.99.0/24 dev_network 2>/dev/null

  # Ensure that live-restore to keep the same IP address is installed
  DAEMON_JSON="/etc/docker/daemon.json"
  # Function to check if jq is installed
  check_jq() {
    if ! command -v jq &>/dev/null; then
      echo "jq is not installed. Installing..."
      sudo apt-get update && sudo apt-get install -y jq
    fi
  }
  check_jq
  if [ ! -f "$DAEMON_JSON" ]; then
    echo "Creating $DAEMON_JSON with live-restore enabled"
    echo '{"live-restore": true}' | sudo tee "$DAEMON_JSON" >/dev/null
  else
    if jq -e '.["live-restore"]' "$DAEMON_JSON" >/dev/null 2>&1; then
      echo "live-restore is already set in $DAEMON_JSON"
      if [ "$(jq -r '.["live-restore"]' "$DAEMON_JSON")" != "true" ]; then
        echo "Updating live-restore to true"
        sudo jq '.["live-restore"] = true' "$DAEMON_JSON" >"$DAEMON_JSON.tmp" && sudo mv "$DAEMON_JSON.tmp" "$DAEMON_JSON"
      fi
    else
      echo "Adding live-restore to $DAEMON_JSON"
      sudo jq '. + {"live-restore": true}' "$DAEMON_JSON" >"$DAEMON_JSON.tmp" && sudo mv "$DAEMON_JSON.tmp" "$DAEMON_JSON"
    fi
  fi
  sudo systemctl reload docker
  echo "Docker daemon configuration updated successfully"

  # Loop to start containers
  for i in $(seq 1 $num_ubuntu_containers); do
    # Create hostname (ub01, ub02, ub03)
    hostname="${hostname_prefix}0${i}"
    echo "Starting fresh new container... ${hostname}"
    # Stop container if it exists
    docker stop ${hostname} >/dev/null 2>&1
    # Remove container if it exists
    docker rm -f ${hostname} >/dev/null 2>&1
    # Start new container
    # docker run -d -t -h ${hostname} --name ${hostname} ${image_name} >/dev/null 2>&1
    # docker run -dit --network my_network --ip 172.18.0.2 your_image
    # docker run -d -t -h ${hostname} --name ${hostname} --restart=always ${image_name} >/dev/null 2>&1

    echo launching.... docker run -d -t -h ${hostname} --name ${hostname} --network dev_network --ip 172.16.99.$(($i + 100)) --restart=always ${image_name}
    docker run -d -t -h ${hostname} --name ${hostname} --network dev_network --ip 172.16.99.$(($i + 100)) --restart=always ${image_name} >/dev/null #2>&1
    if [ $? -eq 0 ]; then
      echo "Container ${hostname} started successfully."
    else
      echo "Failed to start container ${hostname}."
    fi
  done

  echo "All ub01/ub02/ub03 containers with root/P@ started."
  for i in $(seq 1 $num_ubuntu_containers); do
    printf "ub0$i = $(docker inspect ub0$i | grep IPAddress | grep -v SecondaryIPAddresses | sed 's/.* //' | uniq | sed 's/,$//')\n"
  done

  echo "Adding the ub01/ub02/ub03 to /etc/hosts now..."

  # Temporary file for hosts
  temp_hosts="/tmp/hosts.new"
  # Copy current hosts file to temp file
  cp /etc/hosts $temp_hosts
  # Function to update hosts file
  update_hosts() {
    local hostname=$1
    local ip=$2
    # Remove existing entry if it exists
    sed -i "/ $hostname$/d" $temp_hosts
    # Add new entry
    echo "$ip $hostname" >>$temp_hosts
  }
  echo "Updating /etc/hosts with container IP addresses..."
  for i in $(seq 1 $num_ubuntu_containers); do
    hostname="ub0$i"
    # Get container IP
    ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $hostname)
    if [ -n "$ip" ]; then
      update_hosts $hostname $ip
      echo "Updated $hostname with IP $ip"
    else
      echo "Failed to get IP for $hostname"
    fi
  done
  # Replace /etc/hosts with our updated version
  sudo mv $temp_hosts /etc/hosts
  echo "Finished updating /etc/hosts"
  # Display the updated entries
  echo "Updated entries in /etc/hosts:"
  grep "ub0" /etc/hosts
  chmod 777 /etc/hosts

  # Get the public key content
  public_key=$(cat "${ssh_key_path}.pub")
  # Function to add SSH key to a container
  add_ssh_key_to_container() {
    local container_name=$1
    echo "Adding SSH key to $container_name..."
    # Ensure .ssh directory exists and has correct permissions
    docker exec $container_name mkdir -p /root/.ssh
    docker exec $container_name chmod 700 /root/.ssh
    # Add the public key to authorized_keys
    echo "$public_key" | docker exec -i $container_name tee -a /root/.ssh/authorized_keys >/dev/null
    # Set correct permissions for authorized_keys
    docker exec $container_name chmod 600 /root/.ssh/authorized_keys
    echo "SSH key added to $container_name"
  }

  # Add SSH key to each container
  for i in $(seq 1 $num_ubuntu_containers); do
    container_name="ub0$i"
    add_ssh_key_to_container $container_name
  done

  echo "SSH key has been added to all containers."

  echo "Next, this script.... removes existing fingerprints for ub01, ub02, and ub03 from ~/.ssh/known_hosts, and then adds them back to avoid future prompts"

  # Function to remove existing fingerprints
  remove_fingerprints() {
    for i in {1..3}; do
      ssh-keygen -R "ub0$i" 2>/dev/null
      ssh-keygen -R "$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' ub0$i)" 2>/dev/null
    done
    echo "Removed existing fingerprints for ub01, ub02, and ub03"
  }
  # Function to add new fingerprints
  add_fingerprints() {
    for i in {1..3}; do
      container_ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' ub0$i)
      ssh-keyscan -H "ub0$i" >>~/.ssh/known_hosts 2>/dev/null
      ssh-keyscan -H "$container_ip" >>~/.ssh/known_hosts 2>/dev/null
    done
    echo "Added new fingerprints for ub01, ub02, and ub03"
  }
  # Main execution
  echo "Removing existing fingerprints..."
  remove_fingerprints
  echo "Adding new fingerprints..."
  add_fingerprints
  echo "Fingerprint update complete. You should now be able to SSH without prompts."

  echo "OK YOUR ENVIRONMENT IS NOW DONE! 
    You can ssh root@ub01/ub02/ub03 and run anything you want via ansible from this host!!!
    
    Feel free to make a test ansible like: mkdir ansTest01; cd andTest01; touch hosts; touch ansible.cfg; ...
    "
  echo "Step: run_launch_3_ubuntu_containers completed successfully!"

} # END OF run_launch_3_ubuntu_containers

run_launch_1_ubuntu_container() {

  CONTAINER_NAME="ub01"
  NEW_IMAGE_NAME="ub2404"
  # read -p "Enter the name of the $NEW_IMAGE_NAME you would like to create: " CONTAINER_NAME

  while true; do
    read -p "Enter the name of the $NEW_IMAGE_NAME you would like to create: " CONTAINER_NAME
    docker rm -f $CONTAINER_NAME
    if [[ "$CONTAINER_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+$ ]]; then
      if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        echo "Error: A container with the name '$CONTAINER_NAME' already exists. Please choose a different name."
      else
        break
      fi
    else
      echo "Error: Invalid container name. Use only alphanumeric characters, underscores, dots, and hyphens. The name must start with an alphanumeric character."
    fi
  done
  echo "Container name '$CONTAINER_NAME' is valid and available. Continuing..."

  echo "Ok starting '$CONTAINER_NAME' from the new container image called $NEW_IMAGE_NAME..."

  # Number of containers to start
  num_ubuntu_containers=3
  # Image name to use
  image_name="ub2404"
  # Hostname prefix
  hostname_prefix="ub"

  # SETUP MYYYYYYY Make a dev_network
  docker network create --subnet=172.16.99.0/24 dev_network 2>/dev/null

  # Ensure that live-restore to keep the same IP address is installed
  DAEMON_JSON="/etc/docker/daemon.json"
  # Function to check if jq is installed
  check_jq() {
    if ! command -v jq &>/dev/null; then
      echo "jq is not installed. Installing..."
      sudo apt-get update && sudo apt-get install -y jq
    fi
  }
  check_jq
  if [ ! -f "$DAEMON_JSON" ]; then
    echo "Creating $DAEMON_JSON with live-restore enabled"
    echo '{"live-restore": true}' | sudo tee "$DAEMON_JSON" >/dev/null
  else
    if jq -e '.["live-restore"]' "$DAEMON_JSON" >/dev/null 2>&1; then
      echo "live-restore is already set in $DAEMON_JSON"
      if [ "$(jq -r '.["live-restore"]' "$DAEMON_JSON")" != "true" ]; then
        echo "Updating live-restore to true"
        sudo jq '.["live-restore"] = true' "$DAEMON_JSON" >"$DAEMON_JSON.tmp" && sudo mv "$DAEMON_JSON.tmp" "$DAEMON_JSON"
      fi
    else
      echo "Adding live-restore to $DAEMON_JSON"
      sudo jq '. + {"live-restore": true}' "$DAEMON_JSON" >"$DAEMON_JSON.tmp" && sudo mv "$DAEMON_JSON.tmp" "$DAEMON_JSON"
    fi
  fi
  sudo systemctl reload docker
  echo "Docker daemon configuration updated successfully"

  # Loop to start containers
  # for i in $(seq 1 $num_ubuntu_containers); do
  # Create hostname (ub01, ub02, ub03)
  hostname="${hostname_prefix}0${i}"
  hostname=$CONTAINER_NAME
  # echo "Starting fresh new container... ${hostname}"
  # Stop container if it exists
  # docker stop ${hostname} >/dev/null 2>&1
  # Remove container if it exists
  docker rm -f ${hostname} >/dev/null 2>&1
  # Start new container
  # docker run -d -t -h ${hostname} --name ${hostname} ${image_name} >/dev/null 2>&1
  # docker run -dit --network my_network --ip 172.18.0.2 your_image
  # docker run -d -t -h ${hostname} --name ${hostname} --restart=always ${image_name} >/dev/null 2>&1

  echo launching.... docker run -d -t -h ${hostname} --name ${hostname} --network dev_network --restart=always ${image_name}
  docker run -d -t -h ${hostname} --name ${hostname} --network dev_network --restart=always ${image_name} >/dev/null #2>&1
  if [ $? -eq 0 ]; then
    echo "Container ${hostname} started successfully."
  else
    echo "Failed to start container ${hostname}."
  fi
  # done

  echo "New: $hostname containers with root/P@ started."
  # for i in $(seq 1 $num_ubuntu_containers); do
  printf "$hostname = $(docker inspect $hostname | grep IPAddress | grep -v SecondaryIPAddresses | sed 's/.* //' | uniq | sed 's/,$//')\n"
  # done

  echo "Adding the $hostname to /etc/hosts now..."

  # Temporary file for hosts
  temp_hosts="/tmp/hosts.new"
  # Copy current hosts file to temp file
  cp /etc/hosts $temp_hosts
  # Function to update hosts file
  update_hosts() {
    local hostname=$1
    local ip=$2
    # Remove existing entry if it exists
    sed -i "/ $hostname$/d" $temp_hosts
    # Add new entry
    echo "$ip $hostname" >>$temp_hosts
  }
  echo "Updating /etc/hosts with container IP addresses..."
  # for i in $(seq 1 $num_ubuntu_containers); do
  # hostname="ub0$i"
  # Get container IP
  ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $hostname)
  if [ -n "$ip" ]; then
    update_hosts $hostname $ip
    echo "Updated $hostname with IP $ip"
  else
    echo "Failed to get IP for $hostname"
  fi
  # done
  # Replace /etc/hosts with our updated version
  sudo mv $temp_hosts /etc/hosts
  echo "Finished updating /etc/hosts"
  # Display the updated entries
  echo "Updated entries in /etc/hosts:"
  grep "$hostname" /etc/hosts
  chmod 777 /etc/hosts

  echo "Generating or re-using your SSH KEY and adding it to all the 3 ubuntu container targets..."

  # SSH key path
  ssh_key_path="$HOME/.ssh/id_rsa"
  # Generate SSH key if it doesn't exist
  if [ ! -f "$ssh_key_path" ]; then
    echo "Generating new SSH key..."
    ssh-keygen -t rsa -b 4096 -f "$ssh_key_path" -N ""
  else
    echo "SSH key already exists."
  fi
  # Get the public key content
  public_key=$(cat "${ssh_key_path}.pub")
  # Function to add SSH key to a container
  add_ssh_key_to_container() {
    local container_name=$1
    echo "Adding SSH key to $container_name..."
    # Ensure .ssh directory exists and has correct permissions
    docker exec $container_name mkdir -p /root/.ssh
    docker exec $container_name chmod 700 /root/.ssh
    # Add the public key to authorized_keys
    echo "$public_key" | docker exec -i $container_name tee -a /root/.ssh/authorized_keys >/dev/null
    # Set correct permissions for authorized_keys
    docker exec $container_name chmod 600 /root/.ssh/authorized_keys
    echo "SSH key added to $container_name"
  }

  # Add SSH key to each container
  # for i in $(seq 1 $num_ubuntu_containers); do
  container_name=$hostname
  add_ssh_key_to_container $container_name
  # done

  echo "SSH key has been added to all containers."

  echo "Next, this script.... removes existing fingerprints for $hostname from ~/.ssh/known_hosts, and then adds them back to avoid future prompts"

  # Function to remove existing fingerprints
  remove_fingerprints() {
    # for i in {1..3}; do
    ssh-keygen -R "$hostname" 2>/dev/null
    ssh-keygen -R "$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $hostname)" 2>/dev/null
    # done
    echo "Removed existing fingerprints for $hostname"
  }
  # Function to add new fingerprints
  add_fingerprints() {
    # for i in {1..3}; do
    container_ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $hostname)
    ssh-keyscan -H "$hostname" >>~/.ssh/known_hosts 2>/dev/null
    ssh-keyscan -H "$container_ip" >>~/.ssh/known_hosts 2>/dev/null
    # done
    echo "Added new fingerprints for $hostname"
  }
  # Main execution
  echo "Removing existing fingerprints..."
  remove_fingerprints
  echo "Adding new fingerprints..."
  add_fingerprints
  echo "Fingerprint update complete. You should now be able to SSH without prompts."

  echo "OK YOUR ENVIRONMENT IS NOW DONE! 
    You can ssh root@$hostname and run anything you want via ansible from this host!!!
    
    Feel free to make a test ansible like: mkdir ansTest01; cd andTest01; touch hosts; touch ansible.cfg; ...
    "
  echo "Step: run_launch_1_ubuntu_container completed successfully!"

} # END OF run_launch_1_ubuntu_container

launch_lxd_init() {
  #  echo "Disabling FIREWALL DANGEROUSLY!!!!!!!!!!!!!!!!!!!!"
  #  ufw disable
  echo "PURGING EVERYTHING+CONTAINERS AND REINSTALLING LXD SERVICE!!!"
  snap remove lxd --purge

  # lxd / lxc cachyOS leftover stuff cleanup to keep it idiomatic/persistant state
  sudo systemctl stop lxd lxd.socket
  sudo rm -f /var/lib/lxd/unix.socket
  sudo btrfs subvolume delete /var/lib/lxd/storage-pools/default --recursive
  sudo systemctl stop lxd lxd.socket
  for subvol in $(sudo btrfs subvolume list -o /var/lib/lxd/ | awk '{print $NF}' | tac); do
    sudo btrfs subvolume delete "/var/lib/lxd/$subvol"
  done
  sudo rm -rf /var/lib/lxd
  sudo systemctl start lxd.socket
  sudo systemctl start lxd

  snap install lxd
  dnf install -y lxd
  yes | pacman -S --noconfirm --needed lxd 2>/dev/null || echo "Archlinux pacman Failed to install $package"

  echo "Cleaning /etc/hosts from any ub01/ub02/ub03 ..."
  sed -i 's/.*ub0[123].*//' /etc/hosts
  sed -i "s/.*$container_name.*//" /etc/hosts
  chmod 777 /etc/hosts
  echo "Launching: lxd init --minimal ..."
  # archlinux needs this for lxd later...
  lxd init --minimal
  usermod -v 1000000-1000999999 -w 1000000-1000999999 root
  echo "Exposing Lxd WebUI webpage, and starting it up as http://localhost:8443/ "
  lxc config set core.https_address :8443
  echo "Here is your current lxd profile show default -- configuration:"
  lxc profile show default
  echo "
(1) FIRST... [SETUP br0]
First make sure you have a br0, and ping -I br0 google.com is actually working. Its gonna be sumtin' like dis yo:
sudo nmcli connection add type bridge con-name br0 ifname br0
sudo nmcli connection add type bridge-slave con-name br0-slave ifname eno1 master br0
#... set the static ip adress on br0 and remove from eth0 or eno1!!! Then...
sudo nmcli connection down WiredConnection1
sudo nmcli connection up br0

(2) SECOND... [SET DEFAULT TO br0]
IF YOU ALREADY HAVE a br0 ready... THEN..

YOU NEED TO CHANGE THE LXD TO USE br0. SO CHANGE IT FROM...
  eth0:
    name: eth0
    network: lxdbr0
    type: nic
TO...
  eth0:
    name: eth0
    network: lxdbr0  # <---- DELETE THIS LINE
    nictype: bridged # <---- ADD THIS 
    parent: br0      # <---- ADD THIS
    type: nic"
  read -p "Press enter when you are ready to edit it!!!"
  lxc profile edit default
  echo "Remember that UFW HAS TO BE OFF -- TO HAVE YOUR CONTAINERS GET IP ADDRESSES FROM DHCP OUTBOUND!!!"
} # END OF launch_lxd_init

launch_ubuntu_1_lxc_container() {

  local default_name="ub01"
  # local container_name=${1:-$default_name}
  local image="ubuntu:24.04"
  local root_password="P@ssw0rd"

  # @@@@@@@@@ THIS USES RSA NOT ED25519 for NOW, MAYBE UBUNTU 28.04 REQUIRES IT FOR LXC STUFFFFFFFFFFFFFF
  # @@@@@@@@@ THIS USES RSA NOT ED25519 for NOW, MAYBE UBUNTU 28.04 REQUIRES IT FOR LXC STUFFFFFFFFFFFFFF
  # @@@@@@@@@ THIS USES RSA NOT ED25519 for NOW, MAYBE UBUNTU 28.04 REQUIRES IT FOR LXC STUFFFFFFFFFFFFFF
  local public_key=$(cat ~/.ssh/id_rsa.pub)

  # read -p "Enter a name for the $image container (default: $default_name): " container_name
  # container_name=${container_name:-$default_name}

  if [ -z "$1" ]; then
    read -p "Enter a name for the $image container (default: $default_name): " container_name
    container_name=${container_name:-$default_name}
  else
    container_name=$1
  fi

  # LOOPDEVICE- ASK IF THEY WANNA FOR THE LXC
  # Ask whether to create a file-backed loop device for this container
  local loopdev=""
  local loopfile=""

  # DISABLED!!!!!!!!!!!!!!!
  #read -p "Create a 1GB loop device for $container_name? [y/N]: " create_loop
  create_loop="N"

  if [[ "$create_loop" =~ ^[Yy]$ ]]; then
    loopfile="/var/lib/lxd/containers/${container_name}-osd.img"

    echo "Creating 1GB backing file: $loopfile"

    mkdir -p "$(dirname "$loopfile")"
    truncate -s 1G "$loopfile"

    loopdev=$(losetup --find --show "$loopfile")

    if [[ -z "$loopdev" ]]; then
      echo "ERROR: Could not create loop device."
      exit 1
    fi

    echo "Created loop device: $loopdev"
  else
    echo "No loop device requested."
  fi

  lxc delete $container_name --force 2>/dev/null 1>/dev/null
  sed -i "s/.*$container_name.*//" /etc/hosts

  echo "Cleaning any ub01/ub02/ub03 and $container_name from /etc/hosts"
  sed -i 's/.*ub0[123].*//' /etc/hosts
  sed -i "s/.*$container_name.*//" /etc/hosts
  chmod 777 /etc/hosts

  echo "@@ Launching Ubuntu container named $container_name @@"

  # SAFE WAY IS:
  # lxc launch $image $container_name # Safe normal way!

  # UNSAFE WAY IS:
  lxc launch $image $container_name -c security.nesting=true -c security.privileged=true # UNSAFE WAY!

  echo FIXING DNS STATICALLY TO 1.1.1.1!!!!!!!!!!!!!
  lxc exec "$container_name" -- bash -c '
echo "ok starting to fix dns to 1.1.1.1"

# 1. Unlock /etc/resolv.conf in case it was previously made immutable
chattr -i /etc/resolv.conf 2>/dev/null

# 2. Break symlinks and write directly to /etc/resolv.conf
rm -f /etc/resolv.conf
printf "nameserver 1.1.1.1\nnameserver 1.0.0.1\n" > /etc/resolv.conf

# 3. Lock /etc/resolv.conf so DHCP/network managers cannot overwrite it
chattr +i /etc/resolv.conf 2>/dev/null

# 4. Override systemd-resolved
if [ -d "/etc/systemd" ]; then
  mkdir -p /etc/systemd/resolved.conf.d
  printf "[Resolve]\nDNS=1.1.1.1 1.0.0.1\nFallbackDNS=\n" > /etc/systemd/resolved.conf.d/99-force-dns.conf
  systemctl restart systemd-resolved 2>/dev/null
fi

# 5. Override NetworkManager
if [ -d "/etc/NetworkManager" ]; then
  mkdir -p /etc/NetworkManager/conf.d
  printf "[main]\ndns=none\n" > /etc/NetworkManager/conf.d/99-force-dns.conf
  systemctl reload NetworkManager 2>/dev/null || systemctl restart NetworkManager 2>/dev/null
fi

# 6. Override dhclient
if [ -d "/etc/dhcp" ]; then
  grep -q "supersede domain-name-servers" /etc/dhcp/dhclient.conf 2>/dev/null || \
  echo "supersede domain-name-servers 1.1.1.1, 1.0.0.1;" >> /etc/dhcp/dhclient.conf
fi

# 7. Override resolvconf tool
if [ -d "/etc/resolvconf/resolv.conf.d" ]; then
  printf "nameserver 1.1.1.1\nnameserver 1.0.0.1\n" > /etc/resolvconf/resolv.conf.d/head
  resolvconf -u 2>/dev/null
fi

echo "Done. Testing DNS resolution..."
getent hosts cloudflare.com || nslookup cloudflare.com 1.1.1.1
'

  # LOOPDEVICE - MAP THE LOOP123... NOWWWWWWWWW!!!!!!!
  if [[ -n "$loopdev" ]]; then
    echo "Attaching $loopdev to $container_name..."
    # lxc config device add "$container_name" osd disk \
    #   source="$loopdev" \
    #   path="$loopdev"
    lxc config device add "$container_name" osd unix-block \
      source="$loopdev" \
      path="$loopdev"
    if [[ $? -ne 0 ]]; then
      echo "ERROR: Failed to attach $loopdev to $container_name"
      losetup -d "$loopdev"
      exit 1
    fi
    echo "Attached $loopdev to $container_name"
  fi

  lxc config set $container_name raw.lxc "lxc.apparmor.profile=unconfined" # UNSAFE WAY!
  lxc stop $container_name
  lxc start $container_name

  echo "Setting root password..."
  lxc exec $container_name -- bash -c "echo root:$root_password | chpasswd"

  echo "Adding SSH key..."
  lxc exec $container_name -- bash -c "mkdir -p /root/.ssh && chmod 700 /root/.ssh"
  echo "$public_key" | lxc exec $container_name -- tee -a /root/.ssh/authorized_keys >/dev/null
  lxc exec $container_name -- bash -c "chmod 600 /root/.ssh/authorized_keys"

  echo "Enabling password and pubkey auth in sshd_config..."
  lxc exec $container_name -- bash -c "echo 'PasswordAuthentication yes' >> /etc/ssh/sshd_config"
  lxc exec $container_name -- bash -c "echo 'PubkeyAuthentication yes' >> /etc/ssh/sshd_config ; systemctl restart ssh"

  echo "Ensuring the DNS INSIDE THE CONTAINER is using the HOST (assuming 'lxdbr0' is ON THIS HOST, this is ubuntu2404 specific!!!), so they dig/nslookup each other!"
  lxd_dns_server=$(ip a | grep -A99 lxdbr0 | grep -v '.*: ' | grep lxdbr0 | sed 's/.*inet //' | sed 's/\/.*//')
  lxc exec $container_name -- bash -c "sed -i 's/^nameserver/#nameserver/' /etc/resolv.conf; printf '\n#ADDING THE BLDUB HOST AS A DNS SERVER TO THE CONTAINER\nnameserver $lxd_dns_server\n' >> /etc/resolv.conf"

  echo "ADDING IT TO HOST's HOSTS FILE (lol), and ensuring ALL OTHER LXC's are in /etc/hosts... now..."
  temp_hosts=$(mktemp)
  cp /etc/hosts $temp_hosts

  echo "Enabling the linux kernel modules for full network / nat / kubernetes capability..."
  lxc config set $container_name linux.kernel_modules overlay,nf_nat,ip_tables,ip6_tables,netlink_diag,br_netfilter

  echo "SLEEPING for 5... to ENSURE THE CONTAINER IS FULLY UP BEFORE ATTEMPTING TO ADD IP ADDRESS"
  sleep 5
  update_hosts() {
    local hostname=$1
    local ip=$2

    sed -i "/$hostname/d" $temp_hosts
    echo "$ip $hostname" >>$temp_hosts
  }

  echo "Updating /etc/hosts with LXC container IP addresses..."
  for container in $(lxc list --format csv -c n); do
    # Get container IP
    # ip=$(lxc list $container -c 4 --format csv | cut -d' ' -f1)
    ip=$(lxc list $container -c 4 --format csv | grep -v '(docker' | grep -v '(br-' | cut -d' ' -f1)
    echo "For container $container, found ip address: $ip"
    if [ -n "$ip" ]; then
      update_hosts $container $ip
      echo "Updated $container with IP $ip"
    else
      echo "Failed to get IP for $container"
    fi
  done

  # Replace /etc/hosts with our updated version
  sudo mv $temp_hosts /etc/hosts

  # Display the updated entries PRINT IT OUT FOR THEM
  echo "Updated entries in /etc/hosts:"
  grep -E "$(lxc list --format csv -c n | tr '\n' '|' | sed 's/|$//')" /etc/hosts
  chmod 777 /etc/hosts
  echo "Finished updating /etc/hosts"

  echo "Container $container_name successfully launched and configured"
  echo "Root password set to: $root_password"
  echo "SSH key added to container"
  echo "To enter the container, use: lxc exec $container_name bash"
} # End of launch_ubuntu_1_lxc_container

# Check args to see of "./bldub.sh l NEWCONTAINERNAME" was provided
if [ "$1" = "l" ] && [ -n "$2" ]; then
  echo "Container name $2 was provided, creating a lxd container for it..."
  launch_ubuntu_1_lxc_container "$2"
  echo "Finished launching: launch_ubuntu_1_lxc_container"
  exit
fi
# Check args to see the user wanted to MASS DELETE ALL CONTAINERS (like good ol' docker purge...)
if [ "$1" = "d" ]; then
  echo "Lxd Delete all was requested... DELETING ALL LXD CONTAINERS!!! Say goodbye to these:"
  sudo lxc list -c nst4sS
  read -p "PRESS ENTER TO CONTINUE, OR Ctrl + C to QUIT!!! THIS IS YOUR LAST CHANCE."
  lxc list -c n --format csv | xargs lxc delete --force
  echo "Finished REMOVING ALL LXD CONTAINERS!!!!!!!!"
  exit
fi

# ~~MAIN MENU~~
echo "Please select an option (ONLY USE ROOT NOBODY ELSE):"
echo "[1]. Build Host OS with DockerCE/Ansible/Lxd/Libvirt"
echo "[2]. Docker: Build ub2404 fresh container from internet (and fix lxdbr0 for lxc!!!)"
echo "[3]--[d] Docker: CREATE 1 freshubXX (docker container, sshkeygen'ed, root/P@)"
echo "[4]. (OBE/OLD) CREATE 3 fresh ub24.04, 123  (docker container, sshkeygen'ed, root/P@)"
echo "[5]. Lxd: Purge(Everything) & Reinstall, Initialize: 'lxd init --minimal', and Lxd WebUI: http://localhost:8443"
echo "[6]--[l] Lxc: CREATE 1 fresh ubXX   (lxc **UNSAFE ROOTED** container, sshkeygen'ed, root/P@), use sudo -i... then everything is GOOD, plus the .ssh is ONLY FOR ROOT and autoignore warningified!!! /// ALSO YOU CAN DIRECTLY CREATE A LXC via cli ==>  @@ ./bldub.sh l myUb01 @@  "
echo "[7]--[r] Lxc: REMOVE ALL LXC CONTAINERS"
echo "8. EXIT SCRIPT! Try deploying admindash/copypasta/remoteshell-api!"
read -p "Enter your choice (1-5): " choice

case $choice in
1)
  run_build_development_environment
  echo "Finished launching: run_build_development_environment"
  ;;
2)
  run_build_docker_ub2404_baseline
  echo "Finished launching: run_build_docker_ub2404_baseline"
  ;;
3 | d | D)
  run_launch_1_ubuntu_container
  echo "Finished launching: run_launch_1_ubuntu_container"
  ;;
4)
  run_launch_3_ubuntu_containers
  echo "Finished launching: run_launch_3_ubuntu_containers"
  ;;
5)
  launch_lxd_init
  echo "Finished launching: launch_lxd_init, and exposing lxd webpage: http://localhost:8443"
  ;;
6 | l | L)
  echo "No container name was provided, defaulting to creating with name 'ub01'..."
  launch_ubuntu_1_lxc_container
  echo "Finished launching: launch_ubuntu_1_lxc_container"
  ;;
7 | r | R)
  echo "Deleting ALL LXC Containers!!!"
  lxc list
  read -p "PRESS ENTER TO DELETE THEM OR CTRL C TO EXIST"
  lxc list -c n --format csv | xargs -I {} lxc delete {} --force
  ;;
8)
  echo "Exiting..."
  exit 0
  ;;
*)
  echo "Invalid option. Please try again. Exiting"
  exit 1
  ;;
esac

# Workaround I put at the end, so that nvim creates a lazyvim.json, then I can add telescope/rust in it.
# nvim test.rs # dummy filename to ensure any downloads are needed? (Do this once at the end of the bldub)
# sed -i 's/"extras": \[/"extras": \[\n"lazyvim.plugins.extras.lang.rust"\n"lazyvim.plugins.extras.editor.telescope"\n/' ~/.config/nvim/lazyvim.json 2>/dev/null

echo "Script complete."
