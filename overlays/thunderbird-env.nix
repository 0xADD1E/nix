finalPkgs: prevPkgs: {
  thunderbird = (prevPkgs.thunderbird.overrideAttrs (finalAttrs: prevAttrs: {
    makeWrapperArgs = prevAttrs.makeWrapperArgs ++ [ "--prefix" "XDG_DATA_DIRS" ":" "${prevPkgs.glib.getSchemaDataDirPath prevPkgs.gtk3}" ];
  }));
}
