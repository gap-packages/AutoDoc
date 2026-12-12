LoadPackage("AutoDoc");

AutoDoc(rec(
  autodoc := rec(
    files := [ "doc/chapter2.autodoc", "doc/appendix.autodoc" ],
  ),
  gapdoc := rec(
    files := [ "gap/AutoDocTest.gd", "gap/AutoDocTest.gi" ],
  ),
  scaffold := rec(
    includes := [ "_Chapter_SourceAPI.xml", "chapter1.xml" ],
    appendix := [ "_Appendix_Plain-text_appendix.xml", "appendix1.xml" ],
    bib := "AutoDocTest.bib",
    bibstyle := "alphaurl",
  ),
));
