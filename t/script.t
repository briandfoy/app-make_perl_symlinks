use strict;
use warnings;

use Test::More;

use Cwd                   qw(getcwd);
use File::Basename        qw(basename dirname);
use File::Path            qw(make_path);
use File::Spec::Functions qw(catfile file_name_is_absolute rel2abs);
use File::Temp            qw(tempdir);

plan skip_all => 'The fake perls are shell scripts' if $^O eq 'MSWin32';

my $script = rel2abs( catfile( qw(script make_perl_symlinks) ) );
BAIL_OUT( "Could not find $script" ) unless -e $script;

# 5.43.5 is a development version, so the latest links skip it.
my @versions = qw(5.40.3 5.42.1 5.43.5);

my $start = getcwd();
my $dir   = tempdir( CLEANUP => 1 );
chdir $dir or BAIL_OUT( "Could not change to $dir: $!" );

make_fake_perl( 'fakeperls', $_ ) for @versions;

make_path 'links';
write_program( catfile( qw(links real-tool) ), 'echo real-tool' );
symlink 'real-tool',    catfile( qw(links alias) ) or BAIL_OUT( "Could not make alias: $!" );
symlink 'no-such-file', catfile( qw(links dead) )  or BAIL_OUT( "Could not make dead: $!" );

my $perls = rel2abs( 'fakeperls' );
my %first_links;

subtest 'first run' => sub {
	my( $output, $stderr, $exit ) = run_script( qw(fakeperls links) );
	is $exit,   0,  'exits with 0';
	is $stderr, '', 'no warnings or errors';
	like $output, qr/Made 6 symlinks in /, 'counts the links it made';

	%first_links = read_links( 'links' );
	is_deeply
		[ sort keys %first_links ],
		[ sort qw(
			alias real-tool
			cpan cpan-latest cpan5.40.3 cpan5.42.1 cpan5.43.5
			perl perl-latest perl5.40.3 perl5.42.1 perl5.43.5
			) ],
		'makes the expected links, with no doubled versions';

	ok ! exists $first_links{dead}, 'removes the dead link';
	is $first_links{alias}, 'real-tool', 'keeps the live relative link';

	foreach my $version ( @versions ) {
		my $bin = catfile( $perls, "perl-$version", 'bin' );
		is $first_links{"cpan$version"}, catfile( $bin, 'cpan' ),
			"cpan$version points to its perl";

		my $target = $first_links{"perl$version"} // '';
		is dirname( $target ), $bin, "perl$version points into its perl";
		like basename( $target ), qr/\Aperl(?:\Q$version\E)?\z/,
			"perl$version points to perl";
		}

	my $latest_bin = catfile( $perls, 'perl-5.42.1', 'bin' );
	is $first_links{'cpan-latest'}, catfile( $latest_bin, 'cpan' ),
		'cpan-latest points to the latest perl';
	is dirname( $first_links{'perl-latest'} // '' ), $latest_bin,
		'perl-latest points to the latest perl';

	is $first_links{cpan}, catfile( $latest_bin, 'cpan' ),
		'cpan points to the latest perl';
	is dirname( $first_links{perl} // '' ), $latest_bin,
		'perl points to the latest perl';

	foreach my $name ( grep { ! /\A(?:alias|real-tool)\z/ } keys %first_links ) {
		ok file_name_is_absolute( $first_links{$name} // '' ),
			"$name has an absolute target";
		}
	};

subtest 'second run, with absolute paths' => sub {
	my( $output, $stderr, $exit ) = run_script( $perls, rel2abs( 'links' ) );
	is $exit,   0,  'exits with 0';
	is $stderr, '', 'no warnings or errors';
	like $output, qr/Made 0 symlinks in /, 'makes no new links';
	is_deeply { read_links( 'links' ) }, \%first_links, 'changes no links';
	};

subtest 'no perls' => sub {
	make_path 'empty';
	my( $output, $stderr, $exit ) = run_script( qw(empty links) );
	isnt $exit, 0, 'exits with an error';
	like $stderr, qr/Found no perls in /, 'says it found no perls';
	is_deeply { read_links( 'links' ) }, \%first_links, 'changes no links';
	};

subtest 'only development perls' => sub {
	make_fake_perl( 'devperls', '5.43.5' );
	make_path 'devlinks';
	my( $output, $stderr, $exit ) = run_script( qw(devperls devlinks) );
	is $exit,   0,  'exits with 0';
	is $stderr, '', 'no warnings or errors';
	like $output, qr/Found no stable perl/, 'says it found no stable perl';
	is_deeply
		[ sort keys %{ { read_links( 'devlinks' ) } } ],
		[ qw(cpan5.43.5 perl5.43.5) ],
		'makes only the versioned links';
	};

chdir $start;
done_testing();

# Makes a perl-VERSION/bin with perl, perlVERSION and cpan, all shell
# scripts. The perls answer -v with VERSION.
sub make_fake_perl {
	my( $dir, $version ) = @_;
	my $bin = catfile( $dir, "perl-$version", 'bin' );
	make_path $bin;
	my $answer = qq(echo "This is perl 5 (v$version) built for testing");
	write_program( catfile( $bin, 'perl' ),          $answer );
	write_program( catfile( $bin, "perl$version" ), $answer );
	write_program( catfile( $bin, 'cpan' ),          'echo cpan' );
	}

# Returns each name in the directory with its link target, or undef
# for a name that isn't a link.
sub read_links {
	my( $dir ) = @_;
	opendir my $dh, $dir or BAIL_OUT( "Could not open $dir: $!" );
	my %links =
		map { $_ => readlink catfile( $dir, $_ ) }
		grep { ! /\A\.\.?\z/ }
		readdir $dh;
	return %links;
	}

sub run_script {
	my( @args ) = @_;
	delete local $ENV{DEBUG};

	my $stderr_file = 'stderr.txt';
	my $output = `"$^X" "$script" @args 2>$stderr_file`;
	my $exit   = $? >> 8;

	my $stderr = do { local( @ARGV, $/ ) = $stderr_file; <> };
	unlink $stderr_file;

	s/\e\[[0-9;]*m//g for $output, $stderr;
	return ( $output, $stderr, $exit );
	}

sub write_program {
	my( $path, $body ) = @_;
	open my $fh, '>', $path or BAIL_OUT( "Could not write $path: $!" );
	print { $fh } "#!/bin/sh\n$body\n";
	close $fh;
	chmod 0755, $path or BAIL_OUT( "Could not chmod $path: $!" );
	}
