# Helpers shared by the package-level AutoDoc regression tests and by
# regen_tests.g.

# Whether <path> is an XML file written by AutoDoc rather than by hand.
AUTODOC_IsGeneratedXMLFile := function( path )
    local content, name;

    if not IsReadableFile( path ) or not EndsWith( path, ".xml" ) then
        return false;
    fi;

    name := Last( SplitString( path, "/" ) );
    if name in [ "_Chunks.xml", "_entities.xml" ] then
        return true;
    fi;

    content := StringFile( path );
    return PositionSublist( content,
        "This is an automatically generated file" ) <> fail;
end;

# Replace the fixture directory <expected> by copies of <files> in <dir>.
AUTODOC_WriteFixture := function( expected, dir, files )
    local f;

    if IsDirectoryPath( expected ) then
        RemoveDirectoryRecursively( expected );
    fi;
    AUTODOC_CreateDirIfMissing( expected );
    for f in files do
        if not IsReadableFile( Filename( dir, f ) ) then
            Error( "cannot regenerate fixture ", expected,
                   ": missing generated file ", f );
        fi;
        FileString( Concatenation( expected, "/", f ),
                    StringFile( Filename( dir, f ) ) );
    od;
end;

# AUTODOC_RunPackageScenario runs one makedoc-based scenario for the
# tst/AutoDocTest fixture package in an isolated temporary copy.
# Arguments:
#   pkgdir   absolute path to tst/AutoDocTest/
#   olddir   caller's original working directory, restored on exit
#   scenario record describing the scenario to run; it must contain
#            `name` and `makedoc`, and may additionally specify:
#            - `workdir := "subdir"` to run Read(makedoc) from a nested cwd
#            - `stub_gapdoc := true` to skip the expensive GAPDoc post-pass
#            - `doc_expected := "tst/...expected"` for full doc-file diffs
#            - `doc_files := [ ... ]` to restrict doc_expected to these files
#            - `tst_expected := "tst/...expected"` for extracted-test diffs
#            - `doc_present := [ ... ]` / `doc_absent := [ ... ]` for
#              presence/absence checks
#            - `doc_contains := [ [ file, text ], ... ]` to require that a
#              generated file contains the given text
#   regen    optional; if true, rewrite the doc_expected and tst_expected
#            fixtures from this run instead of comparing against them
AUTODOC_RunPackageScenario := function( pkgdir, olddir, scenario, regen... )
    local tempdir, docdir, tstdir, ex_dir, files, expected, actual,
          old_makegapdocdoc, old_copyhtmlstylefiles, old_manuallab,
          old_autodoc_level, old_gapdoc_level, old_warning_level, f,
          source_doc_files, source_tst_files, workdir;

    regen := Length( regen ) > 0 and regen[1] = true;

    tempdir := Filename(
        DirectoryTemporary(),
        Concatenation( "autodoctest-", scenario.name )
    );
    if IsDirectoryPath( tempdir ) then
        RemoveDirectoryRecursively( tempdir );
    fi;

    # Work in a temporary package copy so the checked-in fixture tree stays
    # untouched and the scenario can freely create/remove generated files.
    Exec( Concatenation( "cp -R \"", pkgdir, "\" \"", tempdir, "\"" ) );
    ChangeDirectoryCurrent( tempdir );

    if IsBound( scenario.prepare ) then
        scenario.prepare( tempdir );
    fi;

    docdir := Directory( Concatenation( tempdir, "/doc" ) );
    # Keep only handwritten fixture inputs in doc/. Any pre-existing generated
    # output would otherwise make presence/absence checks depend on stale files
    # from the repository checkout instead of this scenario run.
    source_doc_files := [
        "AutoDocTest.bib",
        "appendix.autodoc",
        "appendix1.xml",
        "chapter1.xml",
        "chapter2.autodoc",
        "extract-examples.xml",
        "manual.six",
    ];
    for f in DirectoryContents( docdir ) do
        if f = "." or f = ".." or f in source_doc_files then
            continue;
        fi;
        RemoveFile( Filename( docdir, f ) );
    od;

    tstdir := Directory( Concatenation( tempdir, "/tst" ) );
    # Likewise, keep the package's test driver but remove any generated .tst
    # files so extract_examples checks only inspect fresh output.
    source_tst_files := [ "testall.g" ];
    for f in DirectoryContents( tstdir ) do
        if f = "." or f = ".." or f in source_tst_files then
            continue;
        fi;
        RemoveFile( Filename( tstdir, f ) );
    od;

    if IsBound( scenario.stub_gapdoc ) and scenario.stub_gapdoc then
        # These scenarios only care about scaffold-side file creation, not the
        # full GAPDoc build. Stub the GAPDoc entry points to keep the test fast
        # and to avoid requiring files that are intentionally not generated.
        old_makegapdocdoc := MakeGAPDocDoc;
        old_copyhtmlstylefiles := CopyHTMLStyleFiles;
        old_manuallab := GAPDocManualLabFromSixFile;
        MakeReadWriteGlobal( "MakeGAPDocDoc" );
        MakeReadWriteGlobal( "CopyHTMLStyleFiles" );
        MakeReadWriteGlobal( "GAPDocManualLabFromSixFile" );
        MakeGAPDocDoc := function( arg... ) return true; end;
        CopyHTMLStyleFiles := function( arg... ) return true; end;
        GAPDocManualLabFromSixFile := function( arg... ) return true; end;

        # AutoDoc checks that manual.six is readable before calling the
        # stubbed GAPDocManualLabFromSixFile hook.
        actual := OutputTextFile( Filename( docdir, "manual.six" ), false );
        CloseStream( actual );
    fi;

    old_autodoc_level := InfoLevel( InfoAutoDoc );
    old_gapdoc_level := InfoLevel( InfoGAPDoc );
    old_warning_level := InfoLevel( InfoWarning );
    SetInfoLevel( InfoAutoDoc, 0 );
    SetInfoLevel( InfoGAPDoc, 0 );
    SetInfoLevel( InfoWarning, 0 );
    if IsBound( scenario.workdir ) then
        workdir := Filename( Directory( tempdir ), scenario.workdir );
        AUTODOC_CreateDirIfMissing( workdir );
        ChangeDirectoryCurrent( workdir );
    fi;
    Read( scenario.makedoc : nopdf );
    SetInfoLevel( InfoAutoDoc, old_autodoc_level );
    SetInfoLevel( InfoGAPDoc, old_gapdoc_level );
    SetInfoLevel( InfoWarning, old_warning_level );

    if IsBound( scenario.stub_gapdoc ) and scenario.stub_gapdoc then
        # Restore the real GAPDoc hooks before the next scenario runs.
        MakeGAPDocDoc := old_makegapdocdoc;
        CopyHTMLStyleFiles := old_copyhtmlstylefiles;
        GAPDocManualLabFromSixFile := old_manuallab;
    fi;

    if IsBound( scenario.doc_expected ) and regen then
        if IsBound( scenario.doc_files ) then
            files := scenario.doc_files;
        else
            files := Filtered( DirectoryContents( docdir ),
                file -> AUTODOC_IsGeneratedXMLFile( Filename( docdir, file ) ) );
        fi;
        AUTODOC_WriteFixture( Concatenation( pkgdir, scenario.doc_expected ),
                              docdir, files );
    elif IsBound( scenario.doc_expected ) then
        # Compare the generated documentation tree against a stored fixture.
        ex_dir := Directory( Concatenation( pkgdir, scenario.doc_expected ) );
        if IsBound( scenario.doc_files ) then
            files := ShallowCopy( scenario.doc_files );
        else
            files := DirectoryContents( ex_dir );
            files := Filtered( files, file -> file <> "." and file <> ".." );
        fi;
        Sort( files );
        for f in files do
            expected := Filename( ex_dir, f );
            actual := Filename( docdir, f );
            if not IsReadableFile( actual ) then
                Error( "missing generated file ", f, " in scenario ", scenario.name );
            fi;
            if 0 <> AUTODOC_Diff( "-u", expected, actual ) then
                Error( "diff detected in scenario ", scenario.name, " for file ", f );
            fi;
        od;
    fi;

    if IsBound( scenario.tst_expected ) and regen then
        files := Filtered( DirectoryContents( tstdir ),
                           file -> EndsWith( file, ".tst" ) );
        AUTODOC_WriteFixture( Concatenation( pkgdir, scenario.tst_expected ),
                              tstdir, files );
    elif IsBound( scenario.tst_expected ) then
        # Compare extracted example tests against stored expected .tst files.
        ex_dir := Directory( Concatenation( pkgdir, scenario.tst_expected ) );
        files := DirectoryContents( ex_dir );
        files := Filtered( files, file -> file <> "." and file <> ".." );
        Sort( files );
        for f in files do
            expected := Filename( ex_dir, f );
            actual := Filename( tstdir, f );
            if not IsReadableFile( actual ) then
                Error( "missing extracted test ", f, " in scenario ", scenario.name );
            fi;
            if 0 <> AUTODOC_Diff( "-u", expected, actual ) then
                Error( "diff detected in scenario ", scenario.name, " for test ", f );
            fi;
        od;
    fi;

    if IsBound( scenario.doc_present ) then
        # Some scenarios only care whether specific files were generated.
        for f in scenario.doc_present do
            actual := Filename( docdir, f );
            if not IsReadableFile( actual ) then
                Error( "missing expected generated file ", f, " in scenario ", scenario.name );
            fi;
        od;
    fi;

    if IsBound( scenario.doc_absent ) then
        # And some assert that a file was intentionally not generated.
        for f in scenario.doc_absent do
            actual := Filename( docdir, f );
            if IsExistingFile( actual ) then
                Error( "unexpected generated file ", f, " in scenario ", scenario.name );
            fi;
        od;
    fi;

    if IsBound( scenario.doc_contains ) then
        for f in scenario.doc_contains do
            actual := Filename( docdir, f[1] );
            if not IsReadableFile( actual ) or
               PositionSublist( StringFile( actual ), f[2] ) = fail then
                Error( "generated file ", f[1], " lacks \"", f[2],
                       "\" in scenario ", scenario.name );
            fi;
        od;
    fi;

    ChangeDirectoryCurrent( olddir );
    RemoveDirectoryRecursively( tempdir );
end;

# The scenarios run by tst/autodoctest-manual.tst; regen_tests.g rewrites
# their fixtures.
AUTODOC_PackageScenarios := [
    # baseline manual output
    rec(
        name := "manual",
        makedoc := "makedoc.g",
        doc_expected := "tst/manual.expected",
    ),
    rec(
        name := "manual-parent-relative",
        makedoc := "../../makedoc.g",
        workdir := "doc/build",
        doc_expected := "tst/manual.expected",
    ),

    # depending on AutoDoc does not enable scanning for AutoDoc comments
    rec(
        name := "no-autodoc-dependency-fallback",
        makedoc := "makedoc-no-autodoc.g",
        stub_gapdoc := true,
        prepare := function( tempdir )
            local file, text;
            file := Concatenation( tempdir, "/PackageInfo.g" );
            text := ReplacedString(
                StringFile( file ),
                "  NeededOtherPackages := [ ],",
                "  NeededOtherPackages := [ [ \"AutoDoc\", \">= 0\" ] ],"
            );
            if PositionSublist( text, "\"AutoDoc\", \">= 0\"" ) = fail then
                Error( "could not add AutoDoc dependency to PackageInfo.g" );
            fi;
            FileString( file, text );
        end,
        doc_present := [ "_entities.xml", "_main.xml", "_title.xml" ],
        doc_absent := [ "_Chapter_SourceAPI.xml",
                        "_Chapter_PlainTextFixture.xml", "_Chunks.xml" ],
    ),

    # entities option variants
    rec(
        name := "entities-record",
        makedoc := "makedoc-entities-record.g",
        doc_expected := "tst/manual-entities-record.expected",
    ),
    rec(
        name := "entities-list",
        makedoc := "makedoc-entities-list.g",
        doc_expected := "tst/manual-entities-list.expected",
    ),

    # chapters placed explicitly via scaffold.includes and scaffold.appendix
    rec(
        name := "chapter-placement",
        makedoc := "makedoc-chapter-placement.g",
        doc_expected := "tst/manual-chapter-placement.expected",
        doc_files := [ "_AutoDocMainFile.xml", "_main.xml" ],
        doc_present := [ "_Chapter_SourceAPI.xml",
                         "_Appendix_Plain-text_appendix.xml" ],
        doc_absent := [ "_AutoDocAppendicesMainFile.xml" ],
    ),

    # title/main page combinations
    rec(
        name := "title-main",
        makedoc := "makedoc-title-main.g",
        stub_gapdoc := true,
        doc_present := [ "_entities.xml", "_main.xml", "_title.xml" ],
        doc_absent := [ "title.xml" ],
        doc_contains := [ [ "_main.xml", "<#Include SYSTEM \"_title.xml\">" ] ],
    ),
    rec(
        name := "notitle-main",
        makedoc := "makedoc-notitle-main.g",
        stub_gapdoc := true,
        doc_present := [ "_entities.xml", "_main.xml" ],
        doc_absent := [ "_title.xml", "title.xml" ],
    ),
    rec(
        name := "title-nomain",
        makedoc := "makedoc-title-nomain.g",
        stub_gapdoc := true,
        doc_present := [ "_entities.xml", "title.xml" ],
        doc_absent := [ "_main.xml", "_title.xml" ],
    ),
    rec(
        name := "notitle-nomain",
        makedoc := "makedoc-notitle-nomain.g",
        stub_gapdoc := true,
        doc_present := [ "_entities.xml" ],
        doc_absent := [ "_main.xml", "_title.xml", "title.xml" ],
    ),
    rec(
        name := "title-main-file",
        makedoc := "makedoc-title-main-file.g",
        stub_gapdoc := true,
        doc_present := [ "_main.xml", "mytitle.xml" ],
        doc_absent := [ "_title.xml", "title.xml" ],
        doc_contains := [ [ "_main.xml", "<#Include SYSTEM \"mytitle.xml\">" ] ],
    ),
    rec(
        name := "title-nomain-file",
        makedoc := "makedoc-title-nomain-file.g",
        stub_gapdoc := true,
        doc_present := [ "_title.xml" ],
        doc_absent := [ "_main.xml", "title.xml" ],
    ),

    # extract_examples variants
    rec(
        name := "examples-chapter",
        makedoc := "makedoc-examples-chapter.g",
        tst_expected := "tst/examples-chapter.expected",
    ),
    rec(
        name := "examples-section",
        makedoc := "makedoc-examples-section.g",
        tst_expected := "tst/examples-section.expected",
    ),
    rec(
        name := "examples-section-keepempty",
        makedoc := "makedoc-examples-section-keepempty.g",
        tst_expected := "tst/examples-section-keepempty.expected",
    ),
    rec(
        name := "examples-section-skipempty",
        makedoc := "makedoc-examples-section-skipempty.g",
        tst_expected := "tst/examples-section-skipempty.expected",
    ),
];

# Number of lines of <text> that report a GAP error.
AUTODOC_CountErrorLines := text ->
    Number( SplitString( text, "\n" ), line -> StartsWith( line, "Error," ) );

# Rewrite the expected output in the test file <file> from its actual
# output, like Test( file, rec( rewriteToFile := true ) ). A failure that
# shows more error lines than were expected means a broken test, not stale
# output, so then <file> stays untouched. Returns the positions of such
# failures as strings "file:line".
AUTODOC_RegenTestFile := function( file )
    local tmp, refused, report, passed, stop_test;

    tmp := Filename( DirectoryTemporary(), "autodoc-regen.tst" );
    refused := [];
    report := function( inp, expout, found, fnam, line, time )
        if AUTODOC_CountErrorLines( found ) >
           AUTODOC_CountErrorLines( expout ) then
            Add( refused, Concatenation( fnam, ":", String( line ) ) );
            Print( "new error output at ", fnam, ":", line, "\n", found );
        fi;
    end;

    # silence STOP_TEST like TestDirectory does
    stop_test := STOP_TEST;
    STOP_TEST := function( arg... ) CallFuncList( STOP_TEST_QUIET, arg ); end;
    passed := Test( file, rec( rewriteToFile := tmp, reportDiff := report ) );
    STOP_TEST := stop_test;
    if not passed and IsEmpty( refused ) then
        FileString( file, StringFile( tmp ) );
    fi;
    RemoveFile( tmp );
    return refused;
end;

# Apply AUTODOC_RegenTestFile to every .tst file below the directory <dir>,
# then fail if any of them showed new error output.
AUTODOC_RegenTestDirectory := function( dir )
    local files, collect, refused;

    files := [];
    collect := function( d )
        local f, path;
        for f in SortedList( DirectoryContents( d ) ) do
            path := Filename( d, f );
            if f in [ ".", ".." ] then
                continue;
            elif IsDirectoryPath( path ) then
                collect( Directory( path ) );
            elif EndsWith( f, ".tst" ) then
                Add( files, path );
            fi;
        od;
    end;
    collect( dir );

    refused := Concatenation( List( files, AUTODOC_RegenTestFile ) );
    if not IsEmpty( refused ) then
        Error( "refusing to record new error output as expected in:\n",
               JoinStringsWithSeparator( refused, "\n" ) );
    fi;
end;
