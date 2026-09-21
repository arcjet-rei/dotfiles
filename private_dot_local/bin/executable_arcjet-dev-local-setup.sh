#!/usr/bin/env bash
# Per-developer customizations applied at the end of setup.sh.
#
# Canonical location: ~/.local/bin/arcjet-dev-local-setup.sh (this file).
# The arcjet monorepo's dev/setup.local.sh (gitignored) is a RELATIVE
# symlink back to here. setup.sh inside OrbStack VMs follows the symlink
# through the /mnt/mac mount, which works because the link target
# traverses the mount (../../.../.local/bin/...) rather than an absolute
# host path that doesn't exist inside the VM. Create the link in a new
# checkout via:
#   cd arcjet/dev && ln -s ../../../../../.local/bin/arcjet-dev-local-setup.sh setup.local.sh
# (adjust the "../"s if your checkout is at a different depth — the
# current value assumes ~/Documents/projects/arcjet-code/arcjet).
#
# setup.sh exports MAC_HOME (the /mnt/mac/Users/<name> path to the host
# home) and SCRIPT_DIR (the arcjet/dev directory) before invoking us.
set -euo pipefail

if [[ -z ${MAC_HOME-} || ! -d ${MAC_HOME} ]]; then
	echo "  MAC_HOME not available, skipping local customizations"
	exit 0
fi

# Copy the starship-claude wrapper from the host. My statusLine command in
# ~/.claude/settings.json is ~/.local/bin/starship-claude, and that path
# resolves inside the VM: setup.sh symlinks ~/.claude to the host, so the
# setting travels but the script it names does not. Its starship config
# (~/.claude/starship.toml) rides along on that same symlink, and jq — which
# the wrapper needs to parse the status line JSON on stdin — is in the base
# image (dev/cloud-init.yml). starship itself is pinned below.
#
# Copied rather than symlinked because the status line re-renders constantly
# and this keeps it off the /mnt/mac mount. Recopied every run so host edits
# propagate to existing VMs.
scsrc="${MAC_HOME}/.local/bin/starship-claude"
if [[ -f ${scsrc} ]]; then
	mkdir -p "${HOME}/.local/bin"
	install -m 0755 "${scsrc}" "${HOME}/.local/bin/starship-claude"
	echo "  Copied starship-claude from host"
else
	echo "  No ~/.local/bin/starship-claude on host, skipping"
fi

# Personal tools kept out of dev/mise.toml so the shared base VM toolchain
# stays minimal for contributors who don't use them. delta is on PATH
# because my host ~/.gitconfig (inherited via [include]) sets it as
# core.pager.
#
# Write to ~/.config/mise/conf.d/personal.toml instead of `mise use -g`:
# dev/setup.sh now symlinks ~/.config/mise/config.toml at dev/mise.toml,
# so `mise use -g` would write through the symlink and stomp the shared
# toolchain config in the repo. mise auto-loads everything in
# ~/.config/mise/conf.d/.
#
# claude and ripgrep are intentionally NOT listed here — both are in
# dev/mise.toml as shared team tools, and conf.d entries don't reliably
# override the global config.toml when both define the same tool
# (config.toml wins in cwd-local walks). Bump either in dev/mise.toml
# directly when a new version is wanted.
#
# Duplicating a shared pin here does not just shadow it, it breaks the
# tool outright. setup.sh runs this script from ${HOME}, the one
# directory where the global config.toml wins, so `mise install` below
# installs dev/mise.toml's version; every other cwd resolves to the
# conf.d version, which was never installed, so nothing lands on PATH.
#
# starship renders the Claude Code status line through the starship-claude
# wrapper copied above; the wrapper calls a bare `starship`, so the mise shim
# has to be on PATH. Pinned to the host version so both render identically.
#
# ruby + opam back the language LSPs Mason installs from non-binary
# sources: ruby-lsp/rubocop are pkg:gem/* (need `gem` on PATH, which the
# mise ruby provides), and ocaml-lsp is pkg:opam/ocaml-lsp-server (built
# via `opam install`, see the opam bootstrap below). mise ships opam as a
# prebuilt binary, but ruby is compiled from source by ruby-build, so it
# needs the -dev headers installed just below before `mise install` runs.
echo "==> Installing personal tools via mise..."
mkdir -p "${HOME}/.config/mise/conf.d"
cat >"${HOME}/.config/mise/conf.d/personal.toml" <<'PERSONAL_MISE_EOF'
[tools]
bun = "1.3.12"
delta = "0.19.2"
fd = "10.2.0"
fzf = "0.56.3"
lazygit = "0.44.1"
neovim = "0.12.1"
opam = "2.5.1"
ruby = "3.4.9"
starship = "1.26.0"
PERSONAL_MISE_EOF

# Build deps for compiling Ruby (ruby-build) and the OCaml compiler (opam
# base-compiler). The base image ships build-essential, libssl-dev,
# pkg-config, curl, git, and unzip (dev/cloud-init.yml); these are the
# extra headers/tools ruby-build and the OCaml toolchain need on top of
# that. Installed from here (local-only) so the shared base image stays
# minimal — apt is pinned to cloud-init's snapshot, so versions stay
# deterministic. Best-effort: warn rather than abort so a sudo/apt hiccup
# doesn't sink the rest of the personal setup.
echo "==> Installing build deps for Ruby + OCaml toolchains..."
ruby_ocaml_apt=(libyaml-dev zlib1g-dev libffi-dev libreadline-dev libgmp-dev libncurses-dev libgdbm-dev m4)
if sudo -n true 2>/dev/null; then
	sudo apt-get update -qq || true
	sudo apt-get install -y -qq "${ruby_ocaml_apt[@]}" ||
		echo "  ⚠ apt install failed; Ruby/OCaml compiles below may fail"
else
	echo "  ⚠ passwordless sudo unavailable; skipping apt build deps (Ruby/OCaml compiles may fail)"
fi

# Personal tools are best-effort: a single compile failure (e.g. ruby)
# should not abort ccstatusline/nvim/alias setup further down. reshim so
# newly compiled ruby sub-binaries (gem, bundler) and the opam shim resolve
# on PATH for the headless nvim/Mason subprocess later.
~/.local/bin/mise install || echo "  ⚠ mise install reported errors (see above)"
~/.local/bin/mise reshim || true

# Initialize opam and a default OCaml switch so Mason can build ocaml-lsp
# (pkg:opam/ocaml-lsp-server → `opam install --destdir=. ocaml-lsp-server`,
# which compiles against the active switch's compiler). opam itself comes
# from mise above; this is the one-time `opam init` + switch it needs.
# - --disable-sandboxing: the OrbStack VM lacks the user namespaces opam's
#   default bubblewrap sandbox requires.
# - --no-setup: don't let opam edit shell rc files (setup.sh owns those);
#   opam persists the current switch in ~/.opam/config, so a fresh shell
#   (the headless nvim/Mason subprocess) still resolves it without
#   `eval $(opam env)`.
# Guarded by a marker because the switch build compiles the compiler from
# source (slow). Runs in a subshell so a failure warns rather than aborting
# the rest of this script, and leaves the marker unset so it retries.
opam_marker="${HOME}/.cache/arcjet-dev/opam-bootstrapped"
if [[ ! -f ${opam_marker} ]] && command -v opam >/dev/null 2>&1; then
	echo "==> Bootstrapping opam + OCaml switch (first run, compiles the compiler, ~5-10min)..."
	if (
		set -e
		export OPAMYES=1 OPAMCONFIRMLEVEL=unsafe-yes OPAMROOT="${HOME}/.opam"
		opam init --bare --disable-sandboxing --no-setup --yes
		opam switch list --short 2>/dev/null | grep -qx default ||
			opam switch create default ocaml-base-compiler --yes
	); then
		mkdir -p "$(dirname "${opam_marker}")"
		touch "${opam_marker}"
		echo "  opam + OCaml switch ready"
	else
		echo "  ⚠ opam bootstrap failed; ocaml-lsp will be unavailable until it succeeds"
	fi
fi

# LazyVim's lazy-lock.json comes along with the copy, pinning plugin
# versions to whatever the host has.
nvimsrc="${MAC_HOME}/.config/nvim"
nvimdst="${HOME}/.config/nvim"
if [[ -d ${nvimsrc} ]]; then
	mkdir -p "${HOME}/.config"
	rm -rf "${nvimdst}"
	cp -R "${nvimsrc}" "${nvimdst}"
	echo "  Copied nvim config from host"
elif [[ ! -d ${nvimdst} ]]; then
	mkdir -p "${HOME}/.config"
	git clone --depth 1 https://github.com/LazyVim/starter "${nvimdst}"
	rm -rf "${nvimdst}/.git"
	echo "  Cloned LazyVim starter into ~/.config/nvim"
else
	echo "  No ~/.config/nvim on host; keeping existing VM config"
fi

# Bootstrap LazyVim + Mason + Treesitter once; Lazy/Mason self-update on
# interactive launches, so a marker skips the slow sync on subsequent
# setup.sh runs.
#
# Three nvim invocations:
#
# Pass 1 runs Lazy! sync to install plugins and run build hooks. This is
# also where nvim-treesitter's build hook installs `tree-sitter-cli` via
# Mason (the `main` branch compiles parsers with the CLI + a C compiler).
# The LazyVim treesitter spec has a known race — its `build` and `config`
# functions both call ensure_treesitter_cli, which trips Mason's "Package
# is already installing" guard. The error is non-fatal (Lazy continues
# syncing the rest of the plugins) so we tolerate it with `|| true`; the
# poll afterward still waits for the CLI install to finish.
#
# Pass 2 force-loads the plugins that lazy-trigger Mason installs on
# filetype/buffer events that never fire in headless mode. The load order
# matters: nvim-lspconfig is what actually computes the LSP server list —
# its `config` filters opts.servers (merged across every enabled LazyVim
# lang extra) and calls mason-lspconfig.setup({ ensure_installed =
# <servers> }). Loading mason-lspconfig.nvim WITHOUT nvim-lspconfig (the
# original behavior) handed it an empty list. mason-nvim-dap (DAP
# adapters), conform (formatters), and nvim-lint (linters) are loaded for
# the same reason; mason.nvim's own ensure_installed loop (NOT headless
# gated) installs the formatter/linter/DAP tools the lang extras merge
# into its opts.
#
# THE LSP SERVER GOTCHA: mason-lspconfig `main` gates its ensure_installed
# install behind `not platform.is_headless` (mason-lspconfig/init.lua) — so
# setup() registers the 20+ server list but never installs it under
# `nvim --headless`. That is why servers used to appear one-by-one the
# first time you opened a file of that filetype interactively. We sidestep
# the guard by calling the feature function directly,
# `require("mason-lspconfig.features.ensure_installed")()`, after the load
# populates settings.current.ensure_installed. The function itself has no
# headless check, so it queues every configured server; the poll below
# then waits for them.
#
# Pass 3 installs the nvim-treesitter parsers. On the `main` branch the
# ensure_installed parsers are compiled ASYNCHRONOUSLY (TS.install():await
# in the plugin's config), and that config only runs on VeryLazy/LazyFile
# events — so headless setup would otherwise quit before any grammar
# compiles, leaving the user to watch them install on first interactive
# launch. We load the plugin (runs setup, registers parser dirs), read the
# merged ensure_installed via LazyVim.opts, then call TS.install(missing)
# and BLOCK on its Task:wait(). install() has an internal per-lang guard,
# so this safely joins any compile the config already kicked off rather
# than double-compiling. tree-sitter-cli from Pass 1 must be present first.
#
# `mason_wait_lua` is the polling barrier after Passes 1 and 2. It blocks
# up to 15 min, returning only when no Mason package reports
# :is_installing(). Iteration uses get_all_package_names() rather than
# get_installed_packages() — the latter only returns already-installed
# packages, so first-time installs are invisible to the poll. Periodic
# print() output (every ~30s) shows what's still in flight; otherwise
# multi-minute installs (codelldb, java-debug-adapter) look like a
# hang. Treesitter compilation is NOT visible to this poll (it isn't a
# Mason package), which is why Pass 3 waits on it separately.
nvim_marker="${HOME}/.cache/arcjet-dev/nvim-bootstrapped"
if [[ ! -f ${nvim_marker} ]] && command -v nvim >/dev/null 2>&1; then
	echo "==> Bootstrapping LazyVim + Mason + Treesitter (first run, can take 5-15min)..."

	# trunk-ignore(shellcheck/SC2016): single-quoted Lua expression — bash should not expand $-references
	mason_wait_lua='do local last = 0; vim.wait(900000, function() local ok, mr = pcall(require, "mason-registry"); if not ok then return true end; local installing = {}; for _, name in ipairs(mr.get_all_package_names()) do local pok, pkg = pcall(mr.get_package, name); if pok and pkg:is_installing() then table.insert(installing, name) end end; if #installing == 0 then return true end; if vim.uv.now() - last > 30000 then last = vim.uv.now(); print("[bootstrap] still installing: " .. #installing .. " packages (" .. table.concat(installing, ", ") .. ")") end; return false end, 2000) end'

	# Synchronously install the LazyVim ensure_installed treesitter parsers
	# and block on the install Task. Tolerant of a single parser failing to
	# compile (pcall) so one bad grammar doesn't abort the whole bootstrap.
	# Bypass mason-lspconfig's headless guard: invoke the ensure_installed
	# feature directly to queue every configured LSP server. settings.current
	# .ensure_installed was populated when nvim-lspconfig's config ran
	# mason-lspconfig.setup during the Lazy! load above.
	# trunk-ignore(shellcheck/SC2016): single-quoted Lua expression — bash should not expand $-references
	lsp_install_lua='do local ok, fn = pcall(require, "mason-lspconfig.features.ensure_installed"); if not (ok and type(fn) == "function") then print("[bootstrap] mason-lspconfig ensure_installed feature unavailable, skipping LSP servers") return end; local s = require("mason-lspconfig.settings").current.ensure_installed or {}; print("[bootstrap] queuing " .. #s .. " LSP servers: " .. table.concat(s, ", ")); pcall(fn) end'

	# trunk-ignore(shellcheck/SC2016): single-quoted Lua expression — bash should not expand $-references
	ts_install_lua='do local ok, TS = pcall(require, "nvim-treesitter"); if not ok then print("[bootstrap] nvim-treesitter not available, skipping parsers") return end; local okopts, opts = pcall(function() return LazyVim.opts("nvim-treesitter") end); local want = (okopts and opts and opts.ensure_installed) or {}; local have = {}; for _, l in ipairs(TS.get_installed("parsers")) do have[l] = true end; local missing = {}; for _, l in ipairs(want) do if not have[l] then table.insert(missing, l) end end; if #missing == 0 then print("[bootstrap] all " .. #want .. " treesitter parsers already installed") return end; print("[bootstrap] installing " .. #missing .. " treesitter parsers: " .. table.concat(missing, ", ")); local iok, err = pcall(function() TS.install(missing, { summary = false }):wait(600000) end); if iok then print("[bootstrap] treesitter parser install complete") else print("[bootstrap] treesitter parser install error: " .. tostring(err)) end end'

	# Pass 1: install plugins + run build hooks (incl. tree-sitter-cli via
	# Mason). Tolerate the nvim-treesitter build/config race (non-fatal).
	nvim --headless \
		-c "Lazy! sync" \
		-c "lua vim.wait(5000)" \
		-c "lua ${mason_wait_lua}" \
		+qa </dev/null || true

	# Pass 2: queue and complete LSP/DAP/format/lint Mason installs.
	# nvim-lspconfig MUST be in the load list — it is what populates
	# mason-lspconfig's ensure_installed with the actual server set.
	nvim --headless \
		-c "Lazy! load nvim-lspconfig mason.nvim mason-lspconfig.nvim mason-nvim-dap.nvim conform.nvim nvim-lint" \
		-c "lua vim.wait(5000)" \
		-c "lua ${lsp_install_lua}" \
		-c "lua ${mason_wait_lua}" \
		+qa </dev/null

	# Pass 3: compile treesitter parsers and block until done.
	nvim --headless \
		-c "Lazy! load nvim-treesitter" \
		-c "lua vim.wait(2000)" \
		-c "lua ${ts_install_lua}" \
		+qa </dev/null

	mkdir -p "$(dirname "${nvim_marker}")"
	touch "${nvim_marker}"
fi

# Seed node_modules in this workspace's worktree so Trunk's @node linters
# (prettier@node, eslint@node) can resolve their binaries from
# ./node_modules/.bin. Without node_modules present, Trunk falls back to
# running `npm install prettier@node` against its own cache, which always
# fails — @node is Trunk syntax, not an npm dist-tag, so npm returns
# ETARGET and the pre-commit hook breaks.
#
# Each OrbStack VM is created by `dev create <name>`, which also creates
# a worktree at ~/Documents/arcjet-dev/<name>/arcjet. The VM hostname
# matches the workspace name, so we can derive the worktree path without
# the dev CLI needing to pass it explicitly.
workspace_name="$(hostname)"
worktree="${MAC_HOME}/Documents/arcjet-dev/${workspace_name}/arcjet"
if [[ -f "${worktree}/package.json" && ! -d "${worktree}/node_modules" ]]; then
	echo "==> Seeding node_modules in workspace worktree (~40s)..."
	(cd "${worktree}" && npm ci)
fi

# Alias g -> git for my shell habits. Appended to both rc files since
# setup.sh already writes prompt/mise-activation to bashrc and zshrc.
for rc in "${HOME}/.bashrc" "${HOME}/.zshrc"; do
	if [[ -f ${rc} ]] && ! grep -q '^alias g=git$' "${rc}"; then
		printf '\n# Added by dev/setup.local.sh\nalias g=git\n' >>"${rc}"
		echo "  Added alias g=git to $(basename "${rc}")"
	fi
done

# fzf key bindings (Ctrl-T / Ctrl-R / Alt-C) + completion for bash. My
# host fish/zsh dotfiles handle this separately; bash needs an explicit
# `eval "$(fzf --bash)"`, available in fzf >= 0.48.
if [[ -f ${HOME}/.bashrc ]] && ! grep -q 'fzf --bash' "${HOME}/.bashrc"; then
	# shellcheck disable=SC2016 # Expressions in single quotes are intentional — they are written to .bashrc for later evaluation
	printf '\n# Added by dev/setup.local.sh\ncommand -v fzf >/dev/null && eval "$(fzf --bash)"\n' >>"${HOME}/.bashrc"
	echo "  Added fzf bash integration to .bashrc"
fi


# Install polytoken (personal eval). The host's polytoken is a macOS
# binary and won't run in these Linux arm64 VMs, and polytoken has no
# mise plugin, so fetch the Linux arm64 release from dl.polytoken.dev
# directly.
#
# Upstream ships a shell installer (curl -fsS https://get.polytoken.dev |
# bash). We deliberately do not use it: fetching the bare binary keeps a
# remote script out of every VM build.
#
# This tracks a channel rather than a fixed version. Upstream removes a
# release's binaries as soon as the next release is published, so a pinned
# version starts 404ing the moment polytoken ships again. The version is
# resolved from channels.json at install time and the download is checked
# against that release's own SHA256SUMS.linux.
#
# Both of those come from dl.polytoken.dev, so the checksum catches a
# corrupted or truncated transfer but is not independent of the server
# serving the binary. channels.json advertises required_keys, but no
# detached signature is published for SHA256SUMS.linux (.asc, .sig and
# .minisig all 404), so there is nothing stronger to verify against.
#
# Set POLYTOKEN_CHANNEL=stable to trail latest. jq is in the base image
# (dev/cloud-init.yml). Idempotent: skipped when the installed binary
# already reports the resolved version. Warns and continues on failure so a
# CDN outage does not abort the rest of this script.
POLYTOKEN_CHANNEL="${POLYTOKEN_CHANNEL:-latest}"
POLYTOKEN_BIN="${HOME}/.local/bin/polytoken"

install_polytoken() {
	local version sha pt_tmp pt_download

	version="$(curl -fsSL --proto '=https' --tlsv1.2 --retry 3 \
		https://dl.polytoken.dev/channels.json |
		jq -re --arg channel "${POLYTOKEN_CHANNEL}" '.channels[$channel]')" || {
		echo "  Could not resolve the polytoken ${POLYTOKEN_CHANNEL} channel"
		return 1
	}
	# The resolved value is interpolated into the download URLs below, so
	# check its shape before trusting it that far.
	if [[ ! ${version} =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
		echo "  polytoken channel ${POLYTOKEN_CHANNEL} gave an unexpected version: ${version}"
		return 1
	fi

	if [[ -x ${POLYTOKEN_BIN} ]] && "${POLYTOKEN_BIN}" --version 2>/dev/null | grep -qF "${version}"; then
		echo "==> polytoken ${version} already installed"
		return 0
	fi

	echo "==> Installing polytoken ${version} (${POLYTOKEN_CHANNEL} channel)..."

	# SHA256SUMS.linux lists both the raw binary and a .zip for each
	# architecture; match the raw linux-arm64 path exactly.
	sha="$(curl -fsSL --proto '=https' --tlsv1.2 --retry 3 \
		"https://dl.polytoken.dev/${version}/SHA256SUMS.linux" |
		awk '$2 == "linux-arm64/polytoken" { print $1 }')"
	if [[ ! ${sha} =~ ^[0-9a-f]{64}$ ]]; then
		echo "  No linux-arm64 checksum in the polytoken ${version} SHA256SUMS.linux"
		return 1
	fi

	pt_tmp="$(mktemp -d)" || return 1
	pt_download="${pt_tmp}/polytoken"
	# trunk-ignore(shellcheck/SC2064): expand pt_tmp now so the trap can find it
	trap "rm -rf '${pt_tmp}'" RETURN

	# Every step below needs an explicit `|| return 1`. This function is
	# called as `install_polytoken || echo ...`, and bash disables `set -e`
	# throughout the body of a function invoked on the left of `||`. Without
	# these, a failed download or a mismatched checksum would fall through to
	# `install` and put an unverified binary on PATH.
	curl -fsSL --proto '=https' --tlsv1.2 --retry 3 \
		"https://dl.polytoken.dev/${version}/linux-arm64/polytoken" \
		-o "${pt_download}" || return 1
	echo "${sha}  ${pt_download}" | sha256sum -c - || return 1
	install -m 0755 "${pt_download}" "${POLYTOKEN_BIN}" || return 1
}

install_polytoken || echo "  Skipped polytoken install (see above)"


# Link host polytoken config into the VM, mirroring how setup.sh links
# ~/.claude. Shares user-global state — config.yaml (provider keys, model
# defaults, integration secrets), permissions.local.yaml (personal grants),
# and prompt_history/ — across all workspaces so each VM starts configured
# instead of empty. MAC_HOME is the /mnt/mac/Users/<name> host home.
#
# Only ~/.config/polytoken is linked. ~/.local/share/polytoken (live daemon
# sessions/ + logs/) is intentionally NOT linked: each VM runs its own
# daemon concurrently and sharing that runtime state would corrupt
# sessions. The daemon recreates ~/.local/share/polytoken fresh per VM.
#
# Per-project permissions live in <repo>/.polytoken/, which is committed
# and travels with each git worktree automatically — no mapping needed.
#
# Safe-link semantics match setup.sh's link_host_path: no-op if already
# linked to the host path; warn-and-skip if a real dir/file exists so an
# in-VM hand-edited config is never silently clobbered.
pt_host_cfg="${MAC_HOME}/.config/polytoken"
pt_vm_cfg="${HOME}/.config/polytoken"
if [[ ! -e ${pt_host_cfg} ]]; then
	echo "  No ~/.config/polytoken on host, skipping polytoken config link"
elif [[ -L ${pt_vm_cfg} ]] && [[ "$(readlink "${pt_vm_cfg}")" == "${pt_host_cfg}" ]]; then
	echo "  polytoken config already linked"
elif [[ -e ${pt_vm_cfg} ]]; then
	echo "  Warning: ~/.config/polytoken exists and is not a symlink, skipping (remove it manually to enable linking)"
else
	mkdir -p "${HOME}/.config"
	ln -s "${pt_host_cfg}" "${pt_vm_cfg}"
	echo "  Linked ~/.config/polytoken -> ${pt_host_cfg}"
fi

# The VM inherits TERM from the host terminal, but its terminfo database
# only holds what Ubuntu ships, and Ghostty's entry is not in it. With no
# match, ncurses falls back to dumb-terminal settings — no colour, no cursor
# addressing — and prints a two-line "No entry for terminal type" banner in
# front of anything that touches terminfo (tput, less, pytest). Importing the
# host's real entry is better than pinning TERM=xterm-256color, which would
# silence the banner by lying about the terminal's capabilities.
#
# macOS names terminfo subdirectories by hex character code
# (78/xterm-ghostty) because its filesystem is case-insensitive; Linux
# ncurses looks for letter-named ones (x/xterm-ghostty). Pointing
# TERMINFO_DIRS straight at the host tree therefore resolves nothing. Stage
# the file under the layout infocmp expects, decompile it there, and let tic
# recompile it natively: the source form crosses platforms, the compiled
# form is not guaranteed to.
#
# xterm-ghostty is tried even when TERM says otherwise, because `dev` may run
# setup.sh without a tty and a VM provisioned then is still one I later ssh
# into from Ghostty.
echo "==> Installing host terminfo entries..."
# MAC_HOME only gets set when the script dir is under the mount, so the
# mount root is a safe literal here — setup.sh hardcodes it the same way.
mac_root="/mnt/mac"
terminfo_installed=0
for term_name in "${TERM-}" xterm-ghostty; do
	[[ -n ${term_name} && ${term_name} != dumb ]] || continue
	infocmp "${term_name}" >/dev/null 2>&1 && continue
	term_hex="$(printf '%x' "'${term_name:0:1}")"
	for host_dir in "${mac_root}"/Applications/*.app/Contents/Resources/terminfo \
		"${mac_root}/usr/share/terminfo" "${mac_root}/opt/homebrew/share/terminfo"; do
		for host_entry in "${host_dir}/${term_hex}/${term_name}" \
			"${host_dir}/${term_name:0:1}/${term_name}"; do
			[[ -f ${host_entry} ]] || continue
			if ! sudo -n true 2>/dev/null; then
				echo "  ⚠ passwordless sudo unavailable; skipping ${term_name} terminfo"
				break 3
			fi
			staging_root="$(mktemp -d)"
			mkdir -p "${staging_root}/${term_name:0:1}"
			cp "${host_entry}" "${staging_root}/${term_name:0:1}/"
			# tic warns that older versions may read the description field as
			# an alias; harmless here, and it still exits 0.
			if TERMINFO="${staging_root}" infocmp -x "${term_name}" |
				sudo tic -x -o /usr/share/terminfo - 2>/dev/null; then
				echo "  Installed ${term_name} terminfo from ${host_entry#"${mac_root}/"}"
				terminfo_installed=1
			else
				echo "  ⚠ could not compile ${term_name} terminfo from ${host_entry}"
			fi
			rm -rf "${staging_root}"
			break 2
		done
	done
done
if ((terminfo_installed == 0)); then
	echo "  No terminfo entries needed"
fi

echo "==> Verifying local installations..."
# trunk-ignore-begin(shellcheck/SC2312): subshell return values are fine here
echo "  bun:     $(bun --version 2>/dev/null || echo 'not found')"
echo "  delta:   $(delta --version 2>/dev/null | head -1 || echo 'not found')"
echo "  fd:      $(fd --version 2>/dev/null || echo 'not found')"
echo "  fzf:     $(fzf --version 2>/dev/null || echo 'not found')"
echo "  lazygit: $(lazygit --version 2>/dev/null | head -1 || echo 'not found')"
echo "  nvim:    $(nvim --version 2>/dev/null | head -1 || echo 'not found')"
echo "  opam:    $(opam --version 2>/dev/null || echo 'not found')"
echo "  ocaml:   $(opam exec -- ocaml --version 2>/dev/null || echo 'not found')"
echo "  rg:      $(rg --version 2>/dev/null | head -1 || echo 'not found')"
echo "  ruby:    $(ruby --version 2>/dev/null || echo 'not found')"
echo "  gem:     $(gem --version 2>/dev/null || echo 'not found')"
echo "  starship: $(starship --version 2>/dev/null | head -1 || echo 'not found')"
echo "  starship-claude: $([[ -x ${HOME}/.local/bin/starship-claude ]] && echo present || echo 'not found')"
echo "  polytoken: $(polytoken --version 2>/dev/null || echo 'not found')"
echo "  terminfo:  $(infocmp -1 "${TERM-dumb}" >/dev/null 2>&1 && echo "${TERM-dumb} present" || echo "${TERM-dumb} MISSING")"
# trunk-ignore-end(shellcheck/SC2312)
