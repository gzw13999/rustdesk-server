#!/usr/bin/env perl
# Replace ring AVX assembly entry points with jumps to non-AVX fallbacks.
use strict;
use warnings;

my %fallbacks = (
    sha512_block_data_order_avx        => "sha512_block_data_order_nohw",
    sha256_block_data_order_avx        => "sha256_block_data_order_ssse3",
    gcm_init_avx                       => "gcm_init_clmul",
    gcm_ghash_avx                      => "gcm_ghash_clmul",
    gcm_init_vpclmulqdq_avx2           => "gcm_init_clmul",
    gcm_ghash_vpclmulqdq_avx2_1        => "gcm_ghash_clmul",
    aes_gcm_enc_update_vaes_avx2       => "aesni_gcm_encrypt",
    aes_gcm_dec_update_vaes_avx2       => "aesni_gcm_decrypt",
    ChaCha20_ctr32_avx2                => "ChaCha20_ctr32_ssse3_4x",
    ecp_nistz256_select_w5_avx2        => "ecp_nistz256_select_w5_nohw",
    ecp_nistz256_select_w7_avx2        => "ecp_nistz256_select_w7_nohw",
    GFp_gcm_init_avx                   => "GFp_gcm_init_clmul",
    GFp_gcm_ghash_avx                  => "GFp_gcm_ghash_clmul",
    GFp_nistz256_avx2_select_w5        => "GFp_nistz256_select_w5",
    GFp_nistz256_avx2_select_w7        => "GFp_nistz256_select_w7",
    GFp_sha512_block_data_order_avx    => "GFp_sha512_block_data_order",
    GFp_sha256_block_data_order_avx    => "GFp_sha256_block_data_order",
    ChaCha20_8x                        => "ChaCha20_4x",
);

my %return_zero = map { $_ => 1 } qw(
    aesni_gcm_encrypt
    aesni_gcm_decrypt
    GFp_aesni_gcm_encrypt
    GFp_aesni_gcm_decrypt
);

my %fallbacks_if_present = (
    chacha20_poly1305_open_avx2 => [qw(chacha20_poly1305_open_sse41 GFp_chacha20_poly1305_open)],
    chacha20_poly1305_seal_avx2 => [qw(chacha20_poly1305_seal_sse41 GFp_chacha20_poly1305_seal)],
);

die "usage: $0 INPUT.S OUTPUT.S\n" unless @ARGV == 2;
open my $in, "<", $ARGV[0] or die "read $ARGV[0]: $!\n";
my @lines = <$in>;
close $in;

my @functions;
my %labels;
for my $line (@lines) {
    if ($line =~ /^\s*\.type\s+([A-Za-z_.\$][A-Za-z0-9_.\$]*),\s*\@function\s*$/) {
        push @functions, $1;
        $labels{$1} = 1;
    }
}

my %avx;
for my $name (@functions) {
    if ($name =~ /avx/i
        || exists $fallbacks{$name}
        || exists $return_zero{$name}
        || exists $fallbacks_if_present{$name}
        || $name =~ /^_aesni_ctr32/)
    {
        $avx{$name} = 1;
    }
}

sub fallback_for {
    my ($name) = @_;
    if (exists $fallbacks_if_present{$name}) {
        for my $candidate (@{ $fallbacks_if_present{$name} }) {
            return $candidate if $labels{$candidate};
        }
    }
    die "no non-AVX fallback registered for $name\n" unless exists $fallbacks{$name};
    return $fallbacks{$name};
}

open my $out, ">", $ARGV[1] or die "write $ARGV[1]: $!\n";
my $skipping = 0;
my $drop_cfi_end = 0;
for my $line (@lines) {
    my $stripped = $line;
    $stripped =~ s/\n\z//;
    if ($drop_cfi_end && $stripped =~ /^\.cfi_endproc/) {
        $drop_cfi_end = 0;
        next;
    }
    $drop_cfi_end = 0;
    if ($stripped =~ /^([A-Za-z_.\$][A-Za-z0-9_.\$]*):/ && $labels{$1}) {
        my $current = $1;
        if ($avx{$current}) {
            print {$out} "$current:\n";
            if ($return_zero{$current} || $current =~ /^_aesni_ctr32/) {
                print {$out} "\txor\t\%eax,\%eax\n";
                print {$out} "\tret\n";
            } else {
                my $fallback = fallback_for($current);
                print {$out} "\tjmp\t$fallback\n";
            }
            $skipping = 1;
            next;
        }
        $skipping = 0;
    }
    if ($skipping) {
        if ($stripped =~ /^\.size\b/) {
            print {$out} $line;
            $skipping = 0;
            $drop_cfi_end = 1;
            next;
        }
        if ($stripped =~ /^\.type/ || $stripped =~ /^\.globl/) {
            $skipping = 0;
        } elsif ($stripped =~ /^#/) {
            print {$out} $line;
            next;
        } else {
            next;
        }
    }
    print {$out} $line;
}
close $out;
