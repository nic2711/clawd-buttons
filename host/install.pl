#!/usr/bin/env perl
# Installs clawd.pl to ~/.claude/ and registers the hooks in ~/.claude/settings.json.
# Existing settings are kept; a backup is created first.
# With --uninstall the Clawd hooks and the script are removed again.
use strict;
use warnings;
use JSON::PP;
use File::Copy qw(copy);
use File::Basename qw(dirname);
use File::Path qw(make_path);
use POSIX qw(strftime);

my $uninstall = grep { $_ eq '--uninstall' } @ARGV;
my $home = $ENV{HOME} or die "HOME ist nicht gesetzt\n";
my $dir = "$home/.claude";
my $settings_file = "$dir/settings.json";
my $script = "$dir/clawd.pl";
my $here = dirname(__FILE__);

make_path($dir);

my $json = JSON::PP->new->pretty->canonical;
my $settings = {};
if (-e $settings_file) {
  open my $in, '<:raw', $settings_file or die "Kann $settings_file nicht lesen: $!\n";
  my $text = do { local $/; <$in> };
  close $in;
  $settings = eval { JSON::PP->new->relaxed->decode($text) }
    or die "$settings_file ist kein gültiges JSON, bitte von Hand prüfen.\n";
  my $backup = "$settings_file.bak." . strftime('%Y%m%d%H%M%S', localtime);
  copy($settings_file, $backup) or die "Backup fehlgeschlagen: $!\n";
  print "✓ Backup: $backup\n";
}

# Remove old Clawd entries (including those of the first version with clawd-status)
my $hooks = $settings->{hooks} //= {};
for my $event (keys %$hooks) {
  next unless ref $hooks->{$event} eq 'ARRAY';
  for my $group (@{ $hooks->{$event} }) {
    next unless ref $group eq 'HASH' && ref $group->{hooks} eq 'ARRAY';
    $group->{hooks} = [ grep { ($_->{command} // '') !~ /clawd/ } @{ $group->{hooks} } ];
  }
  $hooks->{$event} = [ grep { ref $_ ne 'HASH' || !ref $_->{hooks} || @{ $_->{hooks} } } @{ $hooks->{$event} } ];
  delete $hooks->{$event} unless @{ $hooks->{$event} };
}
unlink "$dir/clawd-status";

if ($uninstall) {
  delete $settings->{hooks} unless %$hooks;
  unlink $script;
} else {
  copy("$here/clawd.pl", $script) or die "Kann $script nicht schreiben: $!\n";
  chmod 0755, $script;
  print "✓ $script installiert\n";

  my $run = sub { { type => 'command', command => qq{perl "\$HOME/.claude/clawd.pl" $_[0]} } };
  my %add = (
    PermissionRequest => [ { hooks => [ $run->('permission') ] } ],
    UserPromptSubmit  => [ { hooks => [ $run->('busy') ] } ],
    PostToolUse       => [ { matcher => '*', hooks => [ $run->('busy') ] } ],
    Stop              => [ { hooks => [ $run->('idle') ] } ],
    SessionEnd        => [ { hooks => [ $run->('idle') ] } ],
  );
  push @{ $hooks->{$_} }, @{ $add{$_} } for sort keys %add;
}

open my $out, '>:raw', $settings_file or die "Kann $settings_file nicht schreiben: $!\n";
print $out $json->encode($settings);
close $out;

print $uninstall
  ? "✓ Clawd-Hooks entfernt\n"
  : "✓ Hooks in $settings_file eingetragen\n  Claude Code neu starten, damit die Hooks aktiv werden.\n";
