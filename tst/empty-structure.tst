#
# warnings for chapters, sections and subsections left out because empty
#
gap> START_TEST( "empty-structure.tst" );
gap> dir := DirectoryTemporary();;
gap> WriteFixture := function( name, lines )
>   FileString( Filename( dir, name ),
>               Concatenation( JoinStringsWithSeparator( lines, "\n" ), "\n" ) );
> end;;
gap> ParseAndWrite := function( names )
>   local tree;
>   tree := DocumentationTree();
>   AutoDoc_Parser_ReadFiles(
>       List( names, n -> rec( path := Filename( dir, n ), display := n ) ),
>       tree, CreateDefaultChapterData( "Pkg" ) );
>   WriteDocumentation( tree, dir );
>   return tree;
> end;;

# a typo in a skeleton file creates an empty chapter; its empty section is
# not reported separately
gap> WriteFixture( "skeleton.autodoc", [
>   "@Chapter Usgae",
>   "@Section Intro" ] );;
gap> WriteFixture( "usage.autodoc", [
>   "@Chapter Usage",
>   "@Section Intro",
>   "text" ] );;
gap> tree := ParseAndWrite( [ "skeleton.autodoc", "usage.autodoc" ] );;
#I  WARNING: chapter Usgae is empty and left out of the manual, at skeleton.autodoc:1

# empty sections, subsections and appendices; the first activation is named
gap> WriteFixture( "parts.autodoc", [
>   "@Chapter C",
>   "@Section Empty",
>   "@Section Full",
>   "text",
>   "@Subsection Hollow",
>   "@Section Empty",
>   "@Appendix A" ] );;
gap> tree := ParseAndWrite( [ "parts.autodoc" ] );;
#I  WARNING: section Empty is empty and left out of the manual, at parts.autodoc:2
#I  WARNING: subsection Hollow is empty and left out of the manual, at parts.autodoc:5
#I  WARNING: appendix A is empty and left out of the manual, at parts.autodoc:7

# no warning for structure AutoDoc created without a command
gap> tree := DocumentationTree();;
gap> ChapterInTree( tree, "Bare" );;
gap> SectionInTree( tree, "Bare", "Also_Bare" );;
gap> WriteDocumentation( tree, dir );

#
gap> STOP_TEST( "empty-structure.tst" );
