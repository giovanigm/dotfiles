# Daily-use NixOS commands have been moved to .zshrc functions.
# After 'make deploy', run 'source ~/.zshrc' to use:
#   nixos-rebuild-switch    (was: nixos-rebuild-switch)
#   nixos-check             (was: make check)
#   nixos-clean-broken-generations  (was: make clean-broken-generations)
# setup-nixos has been merged into deploy.

.PHONY: deploy

# Symlink dotfiles into $HOME and set up /etc/nixos → repo
deploy:
	@mkdir -p $(HOME)/.config
	@# Symlink .zshrc
	@zshrc_link="$(HOME)/.zshrc"; \
	zshrc_src="$(CURDIR)/.zshrc"; \
	if [ -L "$$zshrc_link" ]; then \
		rm "$$zshrc_link"; \
	elif [ -f "$$zshrc_link" ]; then \
		echo "Backing up $$zshrc_link → $${zshrc_link}.bak"; \
		mv "$$zshrc_link" "$${zshrc_link}.bak"; \
	fi; \
	ln -sfn "$$zshrc_src" "$$zshrc_link"; \
	echo ".zshrc → $$zshrc_link"
	@# Symlink .XCompose (cedilla: '+c → ç via fcitx5/xkbcommon compose table)
	@xcompose_link="$(HOME)/.XCompose"; \
	xcompose_src="$(CURDIR)/.XCompose"; \
	if [ -L "$$xcompose_link" ]; then \
		rm "$$xcompose_link"; \
	elif [ -f "$$xcompose_link" ]; then \
		echo "Backing up $$xcompose_link → $${xcompose_link}.bak"; \
		mv "$$xcompose_link" "$${xcompose_link}.bak"; \
	fi; \
	ln -sfn "$$xcompose_src" "$$xcompose_link"; \
	echo ".XCompose → $$xcompose_link"
	@# Symlink .claude/statusline.sh
	@mkdir -p $(HOME)/.claude
	@statusline_link="$(HOME)/.claude/statusline.sh"; \
	statusline_src="$(CURDIR)/.claude/statusline.sh"; \
	if [ -L "$$statusline_link" ]; then \
		rm "$$statusline_link"; \
	elif [ -f "$$statusline_link" ]; then \
		echo "Backing up $$statusline_link → $${statusline_link}.bak"; \
		mv "$$statusline_link" "$${statusline_link}.bak"; \
	fi; \
	ln -sfn "$$statusline_src" "$$statusline_link"; \
	echo "statusline.sh → $$statusline_link"
	@# Symlink .claude/hooks/* (per-file, creates ~/.claude/hooks)
	@if [ -d "$(CURDIR)/.claude/hooks" ]; then \
		mkdir -p $(HOME)/.claude/hooks; \
		for f in $(CURDIR)/.claude/hooks/*; do \
			hook="$$(basename "$$f")"; \
			link="$(HOME)/.claude/hooks/$$hook"; \
			if [ -L "$$link" ]; then \
				rm "$$link"; \
			elif [ -f "$$link" ] || [ -d "$$link" ]; then \
				echo "Backing up $$link → $${link}.bak"; \
				mv "$$link" "$${link}.bak"; \
			fi; \
			ln -sfn "$$f" "$$link"; \
			echo "claude hook $$hook → $$link"; \
		done; \
	fi
	@# Symlink .local/bin scripts (per-file, preserves existing files in ~/.local/bin)
	@mkdir -p $(HOME)/.local/bin
	@for f in $(CURDIR)/.local/bin/*; do \
		target="$$(basename "$$f")"; \
		link="$(HOME)/.local/bin/$$target"; \
		if [ -L "$$link" ]; then \
			rm "$$link"; \
		elif [ -f "$$link" ] || [ -d "$$link" ]; then \
			echo "Backing up $$link → $${link}.bak"; \
			mv "$$link" "$${link}.bak"; \
		fi; \
		ln -sfn "$$f" "$$link"; \
		echo "$$target → $$link"; \
	done
	@# Symlink .config dirs
	@for dir in $(CURDIR)/.config/*; do \
		target="$$(basename "$$dir")"; \
		link="$(HOME)/.config/$$target"; \
		if [ "$$target" = "DankMaterialShell" ]; then \
			echo "Skipping $$target (DMS-owned config — plugins linked below)"; \
			continue; \
		fi; \
		if [ "$$target" = "fontconfig" ]; then \
			echo "Skipping $$target (Home-Manager-owned config — conf.d files linked below)"; \
			continue; \
		fi; \
		if [ -L "$$link" ]; then \
			rm "$$link"; \
		elif [ -d "$$link" ] || [ -f "$$link" ]; then \
			echo "Backing up $$link → $${link}.bak"; \
			mv "$$link" "$${link}.bak"; \
		fi; \
		ln -sfn "$$dir" "$$link"; \
		echo "$$target → $$link"; \
	done
	@# Symlink only individual DankMaterialShell plugins — the DMS config dir
	@# is DMS-owned (settings.json, themes/) and must stay real, never a symlink
	@if [ -d "$(CURDIR)/.config/DankMaterialShell/plugins" ]; then \
		mkdir -p $(HOME)/.config/DankMaterialShell/plugins; \
		for pdir in $(CURDIR)/.config/DankMaterialShell/plugins/*; do \
			plugin="$$(basename "$$pdir")"; \
			plink="$(HOME)/.config/DankMaterialShell/plugins/$$plugin"; \
			if [ -L "$$plink" ]; then \
				rm "$$plink"; \
			elif [ -e "$$plink" ]; then \
				echo "Backing up $$plink → $${plink}.bak"; \
				mv "$$plink" "$${plink}.bak"; \
			fi; \
			ln -sfn "$$pdir" "$$plink"; \
			echo "dms plugin $$plugin → $$plink"; \
		done; \
	fi
	@# Symlink only individual fontconfig conf.d files — ~/.config/fontconfig
	@# is Home-Manager-owned (the fonts.fontconfig module regenerates its own
	@# files there), so the dir must stay real, never a symlink
	@if [ -d "$(CURDIR)/.config/fontconfig/conf.d" ]; then \
		mkdir -p $(HOME)/.config/fontconfig/conf.d; \
		for f in $(CURDIR)/.config/fontconfig/conf.d/*; do \
			name="$$(basename "$$f")"; \
			link="$(HOME)/.config/fontconfig/conf.d/$$name"; \
			if [ -L "$$link" ]; then \
				rm "$$link"; \
			elif [ -e "$$link" ]; then \
				echo "Backing up $$link → $${link}.bak"; \
				mv "$$link" "$${link}.bak"; \
			fi; \
			ln -sfn "$$f" "$$link"; \
			echo "fontconfig conf $$name → $$link"; \
		done; \
	fi
	@# Setup /etc/nixos → repo symlink (one-time, idempotent)
	@if [ -L /etc/nixos ]; then \
		echo "/etc/nixos is already a symlink → $$(readlink /etc/nixos)"; \
	elif mountpoint -q /etc/nixos 2>/dev/null; then \
		echo "/etc/nixos is a mount point (impermanence). Run these steps:"; \
		echo "  1. nixos-rebuild-switch    # builds directly from $(CURDIR)/nixos"; \
		echo "  2. sudo reboot     # tmpfiles rule creates the symlink on boot"; \
	elif [ "$$(findmnt -n -o FSTYPE / 2>/dev/null)" = "tmpfs" ]; then \
		echo "Detected tmpfs root (impermanence)."; \
		if grep -rq '^[[:space:]]*"L+\? /etc/nixos' $(CURDIR)/nixos/ 2>/dev/null; then \
			echo "The tmpfiles rule for /etc/nixos is present in your config."; \
			echo "Run: nixos-rebuild-switch && sudo reboot"; \
			echo "On boot, the tmpfiles rule will create the symlink."; \
		else \
			echo "ERROR: tmpfs root detected but no tmpfiles rule found."; \
			echo 'Add this to configuration.nix, then rebuild and reboot:'; \
			echo '  systemd.tmpfiles.rules = [ "L+ /etc/nixos - - - - /home/giovani/dev/dotfiles/nixos" ];'; \
			exit 1; \
		fi; \
	else \
		echo "Backing up /etc/nixos → /etc/nixos.bak"; \
		sudo cp -r /etc/nixos /etc/nixos.bak; \
		sudo rm -rf /etc/nixos; \
		sudo ln -sfn $(CURDIR)/nixos /etc/nixos; \
		echo "/etc/nixos → $(CURDIR)/nixos"; \
	fi
