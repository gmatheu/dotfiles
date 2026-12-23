build_file=.bin/build.sh
build_file_url= 'https://raw.githubusercontent.com/gmatheu/shell-ci-build/master/build.sh'

lint: build.sh
	/bin/bash -c $(build_file)

build.sh:
	mkdir -p .bin
	wget -nc -O $(build_file) $(build_file_url) || echo ""
	chmod +x $(build_file)

build:
	docker build --tag dotfiles .

interactive:
	docker run --rm -it dotfiles /bin/bash

run: build
	docker run --rm -it dotfiles

share: build
	docker run --rm -it -v `pwd`/.:/root/.dotfiles dotfiles /bin/bash

STOW_DIR=${HOME}/.config
#ln-remote-chunk: https://codeberg.org/gmatheu/ln-remote-files/raw/branch/main/chunks/stow.make.inc
## Set this variable above STOW_DIR=<stow directory>
stow-dry-run:
	stow -n .
stow:
	mkdir -p ${STOW_DIR}
	stow .
#ln-remote-chunk:end

stow-home-dry-run:
	stow -n --target=${HOME} --dir=./stow-files-home -v .
stow-home:
	stow --target=${HOME} --dir=./stow-files-home -v .



home-manager-setup:
	nix-channel --add https://github.com/nix-community/home-manager/archive/master.tar.gz home-manager
	nix-channel --update
	nix-shell '<home-manager>' -A install

home-manager-edit:
	home-manager edit
home-manager-switch:
	home-manager switch
home-manager-clean:
	nix-collect-garbage -d

vim-setup:
	curl -sL https://raw.githubusercontent.com/gmatheu/vim-minimal/master/install.sh | sh

nala:
	sudo apt update -q
	sudo apt install -y nala
node:
	curl -fsSL https://deb.nodesource.com/setup_20.x | sudo bash -
	sudo nala install -y nodejs
tmux:
	sudo nala install -y tmux tmuxp ruby
i3:
	sudo nala install -y i3 i3lock i3lock-fancy polybar feh rofi pulseaudio-utils libnotify-bin light dunst flameshot picom xdotool arandr

hypr:
	sudo nala install -y hyprland hyprland-dev hyprlock hypridle hyprpaper xdg-desktop-portal-hyprland waybar slurp wshowkeys wayvnc cmake git
hypr-setup: hypr stow
	${HOME}/.config/hypr/bin/hypr-build-hy3

eget:
	mkdir -p ${HOME}/.local/eget/bin
	wget --no-clobber https://github.com/zyedidia/eget/releases/download/v1.3.4/eget-1.3.4-linux_amd64.tar.gz
	tar -C ${HOME}/.local/eget/bin/ --strip-components 1 --wildcards -xf eget-1.3.4-linux_amd64.tar.gz '*/eget'
	rm eget-1.3.4-linux_amd64.tar.gz
eget-packages: eget
	bash ./scripts/eget-packages.sh

i3-setup: stow i3
neovim-setup: stow eget-packages
	sudo nala install -y luarocks
	bob install stable
	bob use stable
	nvim +'AstroVersion' +'Lazy install' +qall
tmux-setup: tmux
	git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm || echo "tpm repository already there"

ulauncher:
	sudo add-apt-repository universe -y
	sudo add-apt-repository ppa:agornostal/ulauncher -y
	sudo nala update
	sudo nala install ulauncher

bootstrap: nala node tmux i3 eget eget-packages stow home-manager-setup neovim-setup i3-setup tmux-setup cmake direnv build-essential pv golang luarocks fd fdfind
	sudo nala install -y stow neovim kitty htop ripgrep zsh
	sudo chsh -s $$(which zsh) $$(whoami)
	curl -sSf https://raw.githubusercontent.com/lasantosr/intelli-shell/main/install.sh | bash
	zsh -c 'source ~/.zshrc; zplug install;'

vagrant-provision:
	VAGRANT_BOOTSTRAP=true vagrant up --provision

vagrant-default=ssh:
	VAGRANT_BOOTSTRAP=true vagrant ssh
vagrant-ssh:
	vagrant ssh

#ln-remote-chunk: https://codeberg.org/gmatheu/ln-remote-files/raw/branch/main/chunks/ln-remote-files.make.inc
## Execute ln-remote-files and ln-remote-chunks
ln-remote-files:
	bash ln-remote-files
ln-remote-chunk:
	bash ln-remote-chunk
#ln-remote-chunk:end


polybar-test-top:
	polybar -c stow-files/polybar/config.ini top
polybar-actual-top:
	polybar top

.PHONY: build run share build.sh lint starship.toml atuin.toml
