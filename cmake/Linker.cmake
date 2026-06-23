macro(autolang_configure_linker project_name)
  set(autolang_USER_LINKER_OPTION
    "DEFAULT"
      CACHE STRING "Linker to be used")
    set(autolang_USER_LINKER_OPTION_VALUES "DEFAULT" "SYSTEM" "LLD" "GOLD" "BFD" "MOLD" "SOLD" "APPLE_CLASSIC" "MSVC")
  set_property(CACHE autolang_USER_LINKER_OPTION PROPERTY STRINGS ${autolang_USER_LINKER_OPTION_VALUES})
  list(
    FIND
    autolang_USER_LINKER_OPTION_VALUES
    ${autolang_USER_LINKER_OPTION}
    autolang_USER_LINKER_OPTION_INDEX)

  if(${autolang_USER_LINKER_OPTION_INDEX} EQUAL -1)
    message(
      STATUS
        "Using custom linker: '${autolang_USER_LINKER_OPTION}', explicitly supported entries are ${autolang_USER_LINKER_OPTION_VALUES}")
  endif()

  set_target_properties(${project_name} PROPERTIES LINKER_TYPE "${autolang_USER_LINKER_OPTION}")
endmacro()
