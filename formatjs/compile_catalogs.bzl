"""Rule for compiling every locale of an app in one action."""

def _formatjs_compile_catalogs_impl(ctx):
    toolchain = ctx.toolchains["@rules_formatjs//formatjs_cli:toolchain_type"]

    # Outputs are named after inputs, so duplicates would overwrite each other.
    seen = {}
    for src in ctx.files.srcs:
        if src.basename in seen:
            fail("{}: {} and {} would both be compiled to {}".format(
                ctx.label,
                seen[src.basename].short_path,
                src.short_path,
                src.basename,
            ))
        seen[src.basename] = src

    out_dir = ctx.actions.declare_directory(ctx.label.name)
    inputs = list(ctx.files.srcs)

    args = ctx.actions.args()
    args.add("compile")
    args.add_all(ctx.files.srcs)
    args.add_all("--out-folder", [out_dir], expand_directories = False)

    if ctx.file.source:
        args.add("--source-catalog", ctx.file.source)
        inputs.append(ctx.file.source)

    if ctx.attr.format:
        args.add("--format", ctx.attr.format)

    if ctx.attr.ast:
        args.add("--ast")

    if ctx.attr.skip_errors:
        args.add("--skip-errors")

    if ctx.attr.pseudo_locale:
        args.add("--pseudo-locale", ctx.attr.pseudo_locale)

    if ctx.attr.ignore_tag:
        args.add("--ignore-tag")

    ctx.actions.run(
        executable = toolchain.formatjs_cli_info.cli,
        arguments = [args],
        inputs = inputs,
        outputs = [out_dir],
        mnemonic = "FormatjsCompileCatalogs",
        progress_message = "Compiling message catalogs for %{label}",
    )

    return [DefaultInfo(
        files = depset([out_dir]),
        runfiles = ctx.runfiles(files = [out_dir]),
    )]

formatjs_compile_catalogs = rule(
    implementation = _formatjs_compile_catalogs_impl,
    doc = """Compile many translation catalogs into one directory with a single action.

    Unlike `formatjs_compile`, which merges its inputs into one file, this rule writes
    one compiled file per input. The output directory is named after the target and each
    file keeps its input's name. Editing any catalog recompiles all of them.

    Set `source` to leave out translations whose message IDs the app no longer uses.

    Requires a FormatJS CLI that supports `compile --out-folder` and
    `compile --source-catalog`.

    ```starlark
    formatjs_compile_catalogs(
        name = "compiled",
        srcs = glob(["translations/*.json"]),
        source = ":messages",  # from formatjs_extract
        ast = True,
    )
    ```
    """,
    attrs = {
        "srcs": attr.label_list(
            allow_empty = False,
            allow_files = [".json"],
            mandatory = True,
            doc = "Translation catalogs, usually one per locale. File names must be unique.",
        ),
        "source": attr.label(
            allow_single_file = [".json"],
            doc = """Source catalog, such as a `formatjs_extract` target.

            Messages whose IDs are not in this catalog are left out before compiling, so
            stale translations cannot fail the build. Only its top-level keys are read;
            `format` does not apply to it.
            """,
        ),
        "ast": attr.bool(
            default = False,
            doc = "Compile messages to AST so they need no parsing at runtime.",
        ),
        "format": attr.string(
            doc = """Format of `srcs`: `default`, `simple`, `crowdin`, `smartling`,
            `transifex`, or `lokalise`. Uses `default` if not specified.
            """,
        ),
        "skip_errors": attr.bool(
            default = False,
            doc = "Leave out messages that fail to compile instead of failing the build.",
        ),
        "pseudo_locale": attr.string(
            doc = """Generate a pseudo-locale: `xx-LS`, `xx-AC`, `xx-HA`, `en-XA`, or
            `en-XB`. Requires `ast = True`.
            """,
        ),
        "ignore_tag": attr.bool(
            default = False,
            doc = "Treat HTML/XML tags as string literals.",
        ),
    },
    toolchains = ["@rules_formatjs//formatjs_cli:toolchain_type"],
)
