#!/usr/bin/env bats
# Touch ID state reporting (#14). A fake swift simulates LocalAuthentication;
# security(1) is stubbed, so no keychain is touched.
# Helpers check the $output and $status of the `run` they make; ShellCheck
# cannot follow that across bats test functions.
# shellcheck disable=SC2030,SC2031

load '../test_helper'

setup() {
	isolate_home
	use_stubs unit
	use_stubs touchid
	mkdir -p "$HOME/.config/dev-secret"
}

enable_biometric() {
	touch "$HOME/.config/dev-secret/.biometric-enabled"
}

assert_never_prompted() {
	[ ! -e "$BATS_TEST_TMPDIR/touchid.prompts" ]
}

@test "touchid_authenticate check reports each state without prompting" {
	FAKE_TOUCHID_STATE=0 run call_fn touchid_authenticate check
	[ "$status" -eq 0 ]
	FAKE_TOUCHID_STATE=2 run call_fn touchid_authenticate check
	[ "$status" -eq 2 ]
	FAKE_TOUCHID_STATE=3 run call_fn touchid_authenticate check
	[ "$status" -eq 3 ]
	assert_never_prompted
}

@test "touchid_problem explains lockout, missing biometrics and missing swift" {
	run call_fn touchid_problem 3
	[[ "$output" == *"locked after too many failed attempts"* ]]
	[[ "$output" == *"enter your Mac password once"* ]]
	run call_fn touchid_problem 2
	[[ "$output" == *"not available"* ]]
	run call_fn touchid_problem 4
	[[ "$output" == *"xcode-select --install"* ]]
}

@test "doctor reports Touch ID as available when it is usable" {
	FAKE_TOUCHID_STATE=0 run "$DEV_SECRET_BIN" doctor
	[[ "$output" == *"OK Touch ID available"* ]]
	assert_never_prompted
}

@test "doctor warns about a lockout when Touch ID unlock is enabled (#14)" {
	enable_biometric
	FAKE_TOUCHID_STATE=3 run "$DEV_SECRET_BIN" doctor
	[[ "$output" == *"WARN Touch ID locked after too many failed attempts"* ]]
	[[ "$output" != *"OK Touch ID available"* ]]
	assert_never_prompted
}

@test "doctor only informs about Touch ID when unlock is not enabled" {
	FAKE_TOUCHID_STATE=2 run "$DEV_SECRET_BIN" doctor
	[[ "$output" == *"INFO Touch ID not available"* ]]
}

@test "biometric status shows the reason Touch ID cannot be used (#14)" {
	enable_biometric
	FAKE_TOUCHID_STATE=3 run "$DEV_SECRET_BIN" keychain biometric status
	[ "$status" -eq 0 ]
	[[ "$output" == *"Touch ID: locked after too many failed attempts"* ]]
	[[ "$output" == *"Enabled:   yes"* ]]
	assert_never_prompted
}

# The prompt says who is asking, for what, and which secrets (#26). Touch ID is
# cancelled here, so commands stop before they would reach the keychain.

# with_cancelled_touchid PS_CHAIN COMMAND...: see test/stubs/touchid/ps.
with_cancelled_touchid() {
	local chain="$1"
	shift
	enable_biometric
	mkdir -p "$HOME/Library/Keychains"
	touch "$HOME/Library/Keychains/dev-secrets.keychain-db"
	FAKE_PS_CHAIN="$chain" FAKE_TOUCHID_STATE=0 FAKE_TOUCHID_AUTH=1 run "$DEV_SECRET_BIN" "$@"
	[ "$status" -eq 1 ]
	[[ "$output" == *"Touch ID authentication failed or was cancelled"* ]]
	[ ! -e "$BATS_TEST_TMPDIR/security.calls" ]
}

# The reason passed to the dialog, also printed on stderr.
assert_reason() {
	[ "$(cat "$BATS_TEST_TMPDIR/touchid.prompts")" = "prompt: $1" ]
	[[ "$output" == *"Touch ID: $1"* ]]
	rm "$BATS_TEST_TMPDIR/touchid.prompts"
}

@test "the Touch ID prompt names the requester and the secret (#26)" {
	with_cancelled_touchid "/bin/zsh:claude" get GITHUB_TOKEN
	assert_reason "let claude read GITHUB_TOKEN with dev-secret"
}

@test "the Touch ID prompt for run names the command and every secret (#26)" {
	with_cancelled_touchid "/bin/zsh:claude" run GITHUB_TOKEN NPM_TOKEN AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY \
		-- npm publish --access public
	assert_reason 'let claude run "npm publish --access public" with GITHUB_TOKEN, NPM_TOKEN, AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY from dev-secret'
}

@test "the Touch ID prompt puts a long command on one shortened line (#26)" {
	with_cancelled_touchid "make" run GITHUB_TOKEN -- sh -c "$(printf 'echo one\necho two\necho three and more words')"
	assert_reason 'let make run "sh -c echo one echo two echo three an..." with GITHUB_TOKEN from dev-secret'
}

@test "the Touch ID prompt says what set, delete, list and keychain do (#26)" {
	with_cancelled_touchid "-zsh:/Applications/Warp.app/Contents/MacOS/stable" delete GITHUB_TOKEN
	assert_reason "let Warp delete GITHUB_TOKEN from dev-secret"
	with_cancelled_touchid "-zsh:/Applications/Warp.app/Contents/MacOS/stable" list
	assert_reason "let Warp list the secret names in dev-secret"
	with_cancelled_touchid "-zsh:/Applications/Warp.app/Contents/MacOS/stable" keychain unlock
	assert_reason "let Warp unlock the dev-secrets keychain"
	with_cancelled_touchid "-zsh:/Applications/Warp.app/Contents/MacOS/stable" keychain status
	assert_reason "let Warp show the dev-secrets keychain status"

	printf 'placeholder-value' >"$BATS_TEST_TMPDIR/value"
	with_cancelled_touchid "-zsh:/Applications/Warp.app/Contents/MacOS/stable" set GITHUB_TOKEN --stdin <"$BATS_TEST_TMPDIR/value"
	[[ "$(cat "$BATS_TEST_TMPDIR/touchid.prompts")" != *placeholder-value* ]]
	[[ "$output" != *placeholder-value* ]]
	assert_reason "let Warp store GITHUB_TOKEN in dev-secret"
}

@test "the requester is the app, not its helper process (#26)" {
	with_cancelled_touchid "/bin/zsh:/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper (Plugin).app/Contents/MacOS/Code Helper (Plugin)" get GITHUB_TOKEN
	assert_reason "let Visual Studio Code read GITHUB_TOKEN with dev-secret"
}

@test "the Touch ID prompt leaves the requester out when there is none (#26)" {
	with_cancelled_touchid "/bin/zsh:-bash:sh" get GITHUB_TOKEN
	assert_reason "read GITHUB_TOKEN with dev-secret"

	with_cancelled_touchid "" get GITHUB_TOKEN
	assert_reason "read GITHUB_TOKEN with dev-secret"
}

@test "import-env asks for Touch ID after confirming, naming the secrets (#26)" {
	printf 'export GITHUB_TOKEN=placeholder\nexport NPM_TOKEN=placeholder\n' >"$HOME/.zshrc"
	cp "$HOME/.zshrc" "$BATS_TEST_TMPDIR/zshrc.before"
	enable_biometric
	mkdir -p "$HOME/Library/Keychains"
	touch "$HOME/Library/Keychains/dev-secrets.keychain-db"

	FAKE_PS_CHAIN="/bin/zsh:claude" FAKE_TOUCHID_AUTH=1 run "$DEV_SECRET_BIN" import-env "$HOME/.zshrc" <<<"n"
	[ "$status" -eq 1 ]
	[[ "$output" == *"Aborted."* ]]
	assert_never_prompted

	with_cancelled_touchid "/bin/zsh:claude" import-env --yes "$HOME/.zshrc"
	assert_reason "let claude import GITHUB_TOKEN, NPM_TOKEN into dev-secret"
	cmp "$HOME/.zshrc" "$BATS_TEST_TMPDIR/zshrc.before"
}

@test "import-env does not ask for Touch ID when there is nothing to import (#26)" {
	enable_biometric
	mkdir -p "$HOME/Library/Keychains"
	touch "$HOME/Library/Keychains/dev-secrets.keychain-db"
	run "$DEV_SECRET_BIN" import-env
	[ "$status" -eq 0 ]
	[[ "$output" == *"No plaintext env secrets found."* ]]
	assert_never_prompted
}

# The panel below the prompt shows the whole request (#39). dev-secret sends it
# to the Touch ID snippet on its own pipe; the stub saves what arrives.

# sent_parent_pid: the first PID in the process chain dev-secret sent. It is
# dev-secret's real parent, which the ps stub answers for; the PIDs after it are
# the stub's fake ones, from 900001.
sent_parent_pid() {
	local sent=() field
	while IFS= read -r -d '' field; do
		sent+=("$field")
	done <"$BATS_TEST_TMPDIR/touchid.details"
	[[ "${sent[4]}" =~ ^[0-9]+$ ]] && ((sent[4] > 1 && sent[4] < 900000))
	printf '%s' "${sent[4]}"
}

assert_details() {
	cmp "$BATS_TEST_TMPDIR/expected.details" "$BATS_TEST_TMPDIR/touchid.details"
}

@test "run sends the requester, every name and the whole command for the panel (#39)" {
	local long="--message=this argument is far longer than the forty characters the prompt keeps" parent
	with_cancelled_touchid "/bin/zsh:claude" run GITHUB_TOKEN NPM_TOKEN -- \
		deploy "" "two words" 'quo"te' 'back\slash' "$(printf 'line\nfeed')" "café ✓" "$long"

	parent="$(sent_parent_pid)"
	printf '%s\0' claude "$PWD" 1 2 "$parent" zsh 900001 claude 2 GITHUB_TOKEN NPM_TOKEN \
		deploy "" "two words" 'quo"te' 'back\slash' "$(printf 'line\nfeed')" "café ✓" "$long" \
		>"$BATS_TEST_TMPDIR/expected.details"
	assert_details

	# The terminal keeps the short form only.
	[[ "$output" != *"forty characters"* ]]
}

@test "run sends an empty requester when there is none (#39)" {
	local parent
	with_cancelled_touchid "/bin/zsh" run GITHUB_TOKEN -- true
	parent="$(sent_parent_pid)"
	printf '%s\0' "" "$PWD" 1 1 "$parent" zsh 1 GITHUB_TOKEN true >"$BATS_TEST_TMPDIR/expected.details"
	assert_details
}

@test "run sends every process up to PID 1, shells included, for the panel" {
	local parent
	with_cancelled_touchid "-zsh:claude:/System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal" \
		run GITHUB_TOKEN -- true
	parent="$(sent_parent_pid)"
	printf '%s\0' claude "$PWD" 1 3 "$parent" zsh 900001 claude 900002 Terminal 1 GITHUB_TOKEN true \
		>"$BATS_TEST_TMPDIR/expected.details"
	assert_details
}

@test "run sends at most 10 processes and marks a longer chain incomplete" {
	local parent i
	with_cancelled_touchid "p1:p2:p3:p4:p5:p6:p7:p8:p9:p10:p11:p12" run GITHUB_TOKEN -- true
	parent="$(sent_parent_pid)"
	{
		printf '%s\0' p1 "$PWD" 0 10 "$parent" p1
		for ((i = 1; i < 10; i++)); do
			printf '%s\0' $((900000 + i)) "p$((i + 1))"
		done
		printf '%s\0' 1 GITHUB_TOKEN true
	} >"$BATS_TEST_TMPDIR/expected.details"
	assert_details
}

@test "run sends the processes read so far and marks the chain incomplete when ps fails" {
	local parent
	with_cancelled_touchid "/bin/zsh:claude::Terminal" run GITHUB_TOKEN -- true
	parent="$(sent_parent_pid)"
	printf '%s\0' claude "$PWD" 0 2 "$parent" zsh 900001 claude 1 GITHUB_TOKEN true \
		>"$BATS_TEST_TMPDIR/expected.details"
	assert_details

	with_cancelled_touchid "" run GITHUB_TOKEN -- true
	printf '%s\0' "" "$PWD" 0 0 1 GITHUB_TOKEN true >"$BATS_TEST_TMPDIR/expected.details"
	assert_details
}

@test "run sends a working directory with newlines in its name byte for byte" {
	local dir parent
	dir="$BATS_TEST_TMPDIR/$(printf 'new\nline\nx')"
	dir="${dir%x}"
	mkdir "$dir"
	cd "$dir"
	with_cancelled_touchid "/bin/zsh:claude" run GITHUB_TOKEN -- true
	parent="$(sent_parent_pid)"
	printf '%s\0' claude "$dir" 1 2 "$parent" zsh 900001 claude 1 GITHUB_TOKEN true \
		>"$BATS_TEST_TMPDIR/expected.details"
	assert_details
}

@test "run shows the working directory and process chain only in the panel" {
	mkdir "$BATS_TEST_TMPDIR/panel-only-dir"
	cd "$BATS_TEST_TMPDIR/panel-only-dir"
	with_cancelled_touchid "/bin/zsh:claude:/Applications/PanelOnly.app/Contents/MacOS/PanelOnly" \
		run GITHUB_TOKEN -- true
	[[ "$(tr '\0' '\n' <"$BATS_TEST_TMPDIR/touchid.details")" == *panel-only-dir*900002*PanelOnly* ]]

	# The terminal gets the one-line reason and the result, nothing more.
	[ "$output" = "$(printf '%s\n' 'Touch ID: let claude run "true" with GITHUB_TOKEN from dev-secret' \
		'Error: Touch ID authentication failed or was cancelled.')" ]
	[[ "$output" != *panel-only-dir* ]]
	[[ "$output" != *PanelOnly* ]]
	[[ "$output" != *9000* ]]
}

@test "only run sends details for the panel (#39)" {
	with_cancelled_touchid "/bin/zsh:claude" get GITHUB_TOKEN
	with_cancelled_touchid "/bin/zsh:claude" list
	with_cancelled_touchid "/bin/zsh:claude" delete GITHUB_TOKEN
	with_cancelled_touchid "/bin/zsh:claude" keychain unlock
	[ ! -e "$BATS_TEST_TMPDIR/touchid.details" ]
}

# with_touchid_result STATE AUTH: run a command that would leave a marker, with
# Touch ID ending in the given way.
with_touchid_result() {
	enable_biometric
	mkdir -p "$HOME/Library/Keychains"
	touch "$HOME/Library/Keychains/dev-secrets.keychain-db"
	rm -f "$BATS_TEST_TMPDIR/security.calls"
	FAKE_TOUCHID_STATE="$1" FAKE_TOUCHID_AUTH="$2" run "$DEV_SECRET_BIN" run GITHUB_TOKEN -- \
		touch "$BATS_TEST_TMPDIR/command-ran"
	[ ! -e "$BATS_TEST_TMPDIR/command-ran" ]
}

@test "only missing biometrics, a lockout and missing swift fall back to the password (#39)" {
	local state
	for state in 2 3 4; do
		with_touchid_result "$state" 0
		[[ "$output" == *"Falling back to the keychain password."* ]]
		[ "$(cat "$BATS_TEST_TMPDIR/security.calls")" = "unlock-keychain $HOME/Library/Keychains/dev-secrets.keychain-db" ]
	done
	assert_never_prompted
}

@test "an interrupted or failed Touch ID request never asks for the password (#39)" {
	local result
	# 1 cancelled, 5 could not take turns, 70 unexpected, 130 and 143 killed by
	# SIGINT and SIGTERM.
	for result in 1 5 70 130 143; do
		with_touchid_result 0 "$result"
		[ "$status" -eq 1 ]
		[[ "$output" == *"Touch ID"*"failed"* ]]
		[[ "$output" != *"Falling back"* ]]
		[ ! -e "$BATS_TEST_TMPDIR/security.calls" ]
	done
}
