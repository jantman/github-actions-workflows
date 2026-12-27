#!/usr/bin/env perl
# Remove tokens from files, in place. Reviewers run code, code can print its environment or
# the git configuration, and GitHub masks secrets only in the job log, not in artifacts or in
# what is posted.
#
# REDACT_TOKENS holds the tokens this job knows, one per line. They are removed as they are
# and in base64, wherever they sit in the encoded text and however it is wrapped. Any other
# token is found by its shape. Those patterns match only the shapes of real tokens, because
# they also run over code: `weight_sensor_controller` and `x-access-token:${TOKEN}` must survive.
use strict;
use warnings;
use MIME::Base64 qw(encode_base64);

# Line breaks inside base64 output, also when they are escaped in JSON, once or repeatedly.
my $break = qr/(?:\s|\\+[nr])*+/;

my @known;
for my $token (grep { length >= 16 } split /\s+/, $ENV{REDACT_TOKENS} // '') {
  push @known, quotemeta $token;
  # Three bytes make four characters, so what comes before the token shifts its encoding.
  # Characters that also carry bits of a neighbouring byte are left out at both ends.
  for my $shift (0 .. 2) {
    my $bits = 8 * ($shift + length $token);
    my $from = int((8 * $shift + 5) / 6);
    my $text = substr encode_base64(('x' x $shift) . $token, ''), $from, int($bits / 6) - $from;
    push @known, join $break, map { $_ eq '+' ? '[-+]' : $_ eq '/' ? '[_/]' : $_ } split //, $text;
  }
}

for my $file (@ARGV) {
  open my $in, '<:raw', $file or die "$file: $!\n";
  my $text = do { local $/; <$in> } // '';
  close $in or die "$file: $!\n";

  $text =~ s/$_/REDACTED/g for @known;
  $text =~ s#x-access-token:[A-Za-z0-9_][^@"\\\s]+#x-access-token:REDACTED#g;
  # How actions/checkout stores the job's token: the base64 of `x-access-token:<token>`.
  $text =~ s#eC1hY2Nlc3MtdG9rZW46[A-Za-z0-9+/=]+#REDACTED#g;
  $text =~ s#(?:gh[opsur]_(?:[0-9]+_)?[A-Za-z0-9]{30}|github_pat_[A-Za-z0-9]{16}|sk-ant-[a-z]+[0-9]+-)[A-Za-z0-9_.-]*#REDACTED#g;

  open my $out, '>:raw', $file or die "$file: $!\n";
  print $out $text or die "$file: $!\n";
  close $out or die "$file: $!\n";
}
