#############################################################################
##
##  AutoDoc package
##
##  Test the test-file rewriting used by regen_tests.g
##
#############################################################################

gap> START_TEST( "regen.tst" );
gap> ReadPackage( "AutoDoc", "tst/utils.g" );
true
gap> olddir := AUTODOC_CurrentDirectory();;
gap> ChangeDirectoryCurrent( Filename( DirectoryTemporary(), "" ) );
true
gap> file := "regen-sample.tst";;

# stale output gets rewritten
gap> FileString( file, "gap> 1 + 1;\n3\n" );;
gap> AUTODOC_RegenTestFile( file );
[  ]
gap> StringFile( file );
"gap> 1 + 1;\n2\n"

# an expected error may change its message
gap> FileString( file, "gap> Error( \"new\" );\nError, old\n" );;
gap> AUTODOC_RegenTestFile( file );
[  ]
gap> StringFile( file );
"gap> Error( \"new\" );\nError, new\n"

# a new error is refused and the file stays as it was
gap> FileString( file, "gap> 1 + 1;\n2\ngap> Error( \"boom\" );\n" );;
gap> refused := AUTODOC_RegenTestFile( file );;
new error output at regen-sample.tst:3
Error, boom
gap> refused;
[ "regen-sample.tst:3" ]
gap> StringFile( file );
"gap> 1 + 1;\n2\ngap> Error( \"boom\" );\n"
gap> ChangeDirectoryCurrent( olddir );
true

#
gap> STOP_TEST( "regen.tst" );
