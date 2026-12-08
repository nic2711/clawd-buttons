#!/usr/bin/env perl
# Clawd Buttons – bridge between Claude Code and Clawd.
#
# Called by Claude Code hooks:
#   clawd.pl permission   PermissionRequest hook: LED blinks, waits for a
#                         Clawd button and returns Allow / Deny / Always allow
#                         to Claude Code
#   clawd.pl busy|idle    LED on / off
#
# If Clawd is not connected or no button is pressed, the script prints
# nothing. Claude Code then simply shows its normal dialog in the terminal.
#
# Settings (environment variables, e.g. in the "env" block of settings.json):
#   CLAWD_PORT     serial port, if it is not found automatically
#   CLAWD_TIMEOUT  seconds Clawd listens for a button press (default 590)
#
# Uses Perl core modules only, so it runs without extra installs
# (macOS, Linux, Windows/Git Bash).

use strict;
use warnings;
use Fcntl qw(O_RDWR O_NOCTTY O_NONBLOCK :flock);
use POSIX qw(:termios_h);
use File::Spec;

my $cmd = shift(@ARGV) // '';
my $tmp = File::Spec->tmpdir();

# ---------- Find the port ----------
#
# Clawd identifies itself differently depending on the chip:
#   ESP32-S3: serial number "CLAWD"
#   ESP32-C3: "Espressif USB JTAG serial debug unit" (name cannot be changed)
# If there are several candidates, we send "ping" to find out which one is Clawd.

sub candidates {
  return ($ENV{CLAWD_PORT}) if $ENV{CLAWD_PORT};

  if ($^O eq 'msys' || $^O eq 'cygwin') {
    # Windows (Git Bash): find COM ports of Espressif devices via PowerShell,
    # cache the result because PowerShell is slow to start
    my $cache = "$tmp/clawd-port";
    if (open my $c, '<', $cache) {
      chomp(my $p = <$c> // '');
      close $c;
      return ($p) if $p && -e $p;
    }
    my $ps = q{powershell.exe -NoProfile -NonInteractive -Command "Get-CimInstance Win32_PnPEntity | Where-Object { $_.PNPDeviceID -match 'VID_303A' -and $_.Name -match '\(COM(\d+)\)' } | ForEach-Object { $Matches[1] }"};
    my @nums = grep { /^\d+$/ } map { s/\s+//gr } `$ps 2>/dev/null`;
    return map { '/dev/ttyS' . ($_ - 1) } @nums;   # COM5 -> /dev/ttyS4
  }

  # Uniquely named devices first
  my @named = (glob('/dev/cu.usbmodem*CLAWD*'), glob('/dev/serial/by-id/*CLAWD*'),
               glob('/dev/serial/by-id/*Espressif*'));
  return @named if @named;
  # otherwise all USB serial devices (macOS: cu.usbmodem…, Linux: ttyACM…)
  return (glob('/dev/cu.usbmodem*'), glob('/dev/ttyACM*'));
}

sub open_raw {
  my ($port) = @_;
  sysopen(my $fh, $port, O_RDWR | O_NOCTTY | O_NONBLOCK) or return undef;
  my $fd = fileno($fh);
  my $t = POSIX::Termios->new;
  if ($t->getattr($fd)) {          # raw mode: no echo, no line processing
    $t->setiflag(0);
    $t->setoflag(0);
    $t->setlflag(0);
    $t->setcflag(($t->getcflag & ~(CSIZE | PARENB | CSTOPB)) | CS8 | CREAD | CLOCAL);
    $t->setcc(VMIN, 0);
    $t->setcc(VTIME, 0);
    $t->setattr($fd, TCSANOW);
  }
  eval { POSIX::tcflush($fd, TCIFLUSH) };   # discard stale input
  return $fh;
}

sub is_clawd {
  my ($fh) = @_;
  syswrite($fh, "ping\n");
  my ($buf, $end) = ('', time + 1);
  while ($buf !~ /\n/ && time <= $end) {
    my $rin = '';
    vec($rin, fileno($fh), 1) = 1;
    next unless select(my $r = $rin, undef, undef, 0.2) > 0;
    my $n = sysread($fh, my $c, 100);
    $buf .= $c if $n;
  }
  return $buf =~ /^clawd\b/m;
}

sub open_port {
  my @ports = grep { -e $_ } candidates();
  if (@ports == 1) {
    return open_raw($ports[0]);
  }
  for my $p (@ports) {             # several candidates: ask each one
    my $fh = open_raw($p) or next;
    if (is_clawd($fh)) {
      if ($^O eq 'msys' || $^O eq 'cygwin') {
        if (open my $c, '>', "$tmp/clawd-port") { print $c "$p\n"; close $c }
      }
      return $fh;
    }
    close $fh;
  }
  return undef;
}

sub send_line {
  my ($fh, $line) = @_;
  syswrite($fh, "$line\n");
}

# ---------- busy / idle ----------

if ($cmd eq 'busy' || $cmd eq 'idle') {
  local $/; my $discard = <STDIN>;   # discard the hook JSON on stdin
  my $fh = open_port() or exit 0;
  send_line($fh, $cmd);
  exit 0;
}

# ---------- permission ----------

exit 0 unless $cmd eq 'permission';

my $input = do { local $/; <STDIN> } // '';
require JSON::PP;
my $json = JSON::PP->new;
my $req = eval { $json->decode($input) } || {};

# Questions from Claude are not permissions -> normal dialog
exit 0 if ($req->{tool_name} // '') eq 'AskUserQuestion';

# Only one request at a time goes to Clawd (multiple sessions)
open(my $lock, '>', "$tmp/clawd.lock") or exit 0;
flock($lock, LOCK_EX | LOCK_NB) or exit 0;

my $fh = open_port() or exit 0;
my $timeout = $ENV{CLAWD_TIMEOUT} || 590;   # just below the 600 s hook limit
send_line($fh, "wait $timeout");

# Denying with Esc in the terminal makes Claude Code kill this hook.
# Tell Clawd first, so the LED stops blinking.
for my $sig (qw(TERM INT HUP PIPE)) {
  $SIG{$sig} = sub { send_line($fh, 'release'); exit 0 };
}

# ---------- Detect an answer given in the terminal ----------
# The terminal dialog stays usable the whole time. If it is answered there,
# Claude Code does not kill this hook. So we watch the transcript: as soon as
# a tool_result for the tool call appears, the request is settled and Clawd
# stops waiting.

my $canon = JSON::PP->new->canonical;
my $want = eval { $canon->encode([$req->{tool_name} // '', $req->{tool_input} // {}]) } // '';
my ($tr_path, $tr_pos, $tr_rest, $tool_id) = ($req->{transcript_path}, 0, '', undef);
my %has_result;

sub answered_elsewhere {
  return 0 unless $tr_path && open(my $t, '<:raw', $tr_path);
  seek($t, $tr_pos, 0);
  my $data = do { local $/; <$t> } // '';
  close $t;
  $tr_pos += length $data;
  $data = $tr_rest . $data;
  my @lines = split /\n/, $data, -1;
  $tr_rest = pop @lines;   # keep an incomplete last line for later
  for my $l (@lines) {
    next unless $l =~ /tool_use|tool_result/;
    my $e = eval { $json->decode($l) } or next;
    my $content = ref $e->{message} eq 'HASH' ? $e->{message}{content} : undef;
    next unless ref $content eq 'ARRAY';
    for my $c (@$content) {
      next unless ref $c eq 'HASH';
      if (($c->{type} // '') eq 'tool_use'
          && (eval { $canon->encode([$c->{name} // '', $c->{input} // {}]) } // '') eq $want) {
        $tool_id = $c->{id};   # the last matching call is ours
      } elsif (($c->{type} // '') eq 'tool_result' && $c->{tool_use_id}) {
        $has_result{ $c->{tool_use_id} } = 1;
      }
    }
  }
  return $tool_id && $has_result{$tool_id} ? 1 : 0;
}

my ($answer, $buf) = (undef, '');
my $deadline = time + $timeout;
while (!$answer && time < $deadline) {
  last if answered_elsewhere();
  my $rin = '';
  vec($rin, fileno($fh), 1) = 1;
  my $n = select(my $rout = $rin, undef, undef, 0.5);
  if ($n < 0) { select(undef, undef, undef, 0.5); next }   # e.g. interrupted by a signal
  next unless $n;
  my $got = sysread($fh, my $chunk, 256);
  last if defined $got && $got == 0;   # device unplugged
  next unless $got;
  $buf .= $chunk;
  while ($buf =~ s/^([^\n]*)\n//) {
    my $line = $1 =~ s/\s+//gr;
    if ($line =~ /^(allow|deny|always)$/) { $answer = $line; last }
  }
}

unless ($answer) {
  send_line($fh, 'release');   # LED off, buttons back to fallback mode
  exit 0;                      # no output -> normal dialog
}

my $decision;
if ($answer eq 'deny') {
  # Like Esc in the dialog: deny and stop Claude
  $decision = { behavior => 'deny', message => 'Abgelehnt über Clawd', interrupt => JSON::PP::true() };
  send_line($fh, 'idle!');
} else {
  $decision = { behavior => 'allow' };
  $decision->{updatedInput} = $req->{tool_input} if ref $req->{tool_input} eq 'HASH';
  # "Always allow" = option 2 in the terminal dialog. It matches Claude Code's
  # first suggestion, e.g.
  #   Bash:        addRules / addDirectories  ("Yes, and don't ask again …")
  #   Edit/Write:  setMode acceptEdits        ("Yes, allow all edits during this session")
  # Further suggestions are not applied. Without a suitable suggestion
  # the request is allowed once.
  my $first = ref $req->{permission_suggestions} eq 'ARRAY' ? $req->{permission_suggestions}[0] : undef;
  if ($answer eq 'always' && ref $first eq 'HASH') {
    my $type = $first->{type} // '';
    my $ok = ($type eq 'addRules' && ($first->{behavior} // '') eq 'allow')
          || $type eq 'addDirectories'
          || ($type eq 'setMode' && ($first->{mode} // '') eq 'acceptEdits');
    $decision->{updatedPermissions} = [$first] if $ok;
  }
  send_line($fh, 'busy!');
}

print $json->encode({
  hookSpecificOutput => { hookEventName => 'PermissionRequest', decision => $decision },
}), "\n";
exit 0;
