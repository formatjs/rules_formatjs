"""Analysis tests for formatjs_compile_catalogs."""

_ActionsInfo = provider("Actions registered by the target under test.", fields = ["actions"])

def _actions_aspect_impl(target, _ctx):
    return [_ActionsInfo(actions = target.actions)]

_actions_aspect = aspect(implementation = _actions_aspect_impl)

def _single_action_test_impl(ctx):
    actions = ctx.attr.target[_ActionsInfo].actions
    problems = []
    if len(actions) != 1:
        problems.append("expected one action, got {}".format([a.mnemonic for a in actions]))
    else:
        # Drop the executable and the configuration-dependent output root.
        bin_dir = ctx.bin_dir.path + "/"
        argv = [arg.removeprefix(bin_dir) for arg in actions[0].argv[1:]]
        if argv != ctx.attr.expected_args:
            problems.append("expected arguments {}, got {}".format(ctx.attr.expected_args, argv))
    return [AnalysisTestResultInfo(
        success = not problems,
        message = "\n".join(problems),
    )]

single_action_test = rule(
    implementation = _single_action_test_impl,
    analysis_test = True,
    attrs = {
        "expected_args": attr.string_list(mandatory = True),
        "target": attr.label(aspects = [_actions_aspect], mandatory = True),
    },
)

def _failure_test_impl(ctx):
    target = ctx.attr.target[0]
    messages = []
    if AnalysisFailureInfo in target:
        messages = [cause.message for cause in target[AnalysisFailureInfo].causes.to_list()]
    return [AnalysisTestResultInfo(
        success = any([ctx.attr.expected_message in message for message in messages]),
        message = "expected a failure containing '{}', got {}".format(ctx.attr.expected_message, messages),
    )]

failure_test = rule(
    implementation = _failure_test_impl,
    analysis_test = True,
    attrs = {
        "expected_message": attr.string(mandatory = True),
        "target": attr.label(
            cfg = analysis_test_transition(
                settings = {"//command_line_option:allow_analysis_failures": "True"},
            ),
            mandatory = True,
        ),
    },
)
