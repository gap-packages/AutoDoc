#############################################################################
##
##  AutoDoc package
##
##  Test the behavior of AutoDoc on the minimal AutoDocTest package
##
#############################################################################

gap> START_TEST( "autodoctest-manual.tst" );

# temporarily change info levels to suppress all GAPDoc output
gap> oldGAPDocLevel := InfoLevel( InfoGAPDoc );;
gap> oldWarningLevel := InfoLevel( InfoWarning );;
gap> SetInfoLevel( InfoGAPDoc, 0 );
gap> SetInfoLevel( InfoWarning, 0 );

# prepare a temporary package copy and run there
gap> olddir := AUTODOC_CurrentDirectory();;
gap> pkgdir := DirectoriesPackageLibrary( "AutoDoc", "tst/AutoDocTest" );;
gap> pkgdir := pkgdir[1];;
gap> pkgdir := Filename( pkgdir, "" );;
gap> if not AUTODOC_IsAbsolutePath( pkgdir ) then
>   pkgdir := Concatenation( olddir, "/", pkgdir );
> fi;
gap> ReadPackage( "AutoDoc", "tst/utils.g" );
true

# run every scenario; see AUTODOC_PackageScenarios in tst/utils.g
gap> for scenario in AUTODOC_PackageScenarios do
>   AUTODOC_RunPackageScenario( pkgdir, olddir, scenario );
> od;

# restore info levels and current directory
gap> SetInfoLevel( InfoGAPDoc, oldGAPDocLevel );
gap> SetInfoLevel( InfoWarning, oldWarningLevel );
gap> ChangeDirectoryCurrent(olddir);
true

#
gap> STOP_TEST( "autodoctest-manual.tst" );
