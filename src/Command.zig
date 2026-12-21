//! Container Argument for Sub Commands, Options, and Values.
//!
//! A Command may contain any mix of those Arguments or none at all if it's to be used as a standalone Command.
//!
//! End User Example:
//!
//! ```
//! # Standalone Command
//! myapp help
//!
//! # Command w/ Options and Values
//! myapp -d "This Value belongs to the 'd' Option." --toggle "This is a standalone Value."
//! 
//! # Command w/ Sub Command
//! myapp --opt "Option for 'myapp' Command." subcmd --subcmd_opt "Option for 'subcmd' Sub Command."
//! ```

const std = @import("std");
const ascii = std.ascii;
const builtin = std.builtin;
const fmt = std.fmt;
const heap = std.heap;
const json = std.json;
const log = std.log.scoped(.cova);
const mem = std.mem;
const sort = std.sort;
const ArrayList = std.ArrayList;
const Io = std.Io;
const StaticStringMap = std.StaticStringMap;
const StringArrayHashMap = std.StringArrayHashMapUnmanaged;
const StringHashMap = std.StringHashMapUnmanaged;

const toLower = ascii.toLower;
const toUpper = ascii.toUpper;

const Option = @import("Option.zig");
const Value = @import("Value.zig");
const utils = @import("utils.zig");
const MultiSliceF = utils.MultiSliceFormatter;


/// Config for custom Command Types. 
pub const Config = struct {
    /// Option Config for this Command Type.
    opt_config: Option.Config = .{},
    /// Value Config for this Command Type.
    val_config: Value.Config = .{},

    /// The Global Help Prefix for all instances of this Command Type.
    /// This can be overwritten per instance using the `help_prefix` field. 
    global_help_prefix: []const u8 = "",

    /// A custom Help function to override the default `help()` function globally for ALL Command instances of this custom Command Type.
    /// This function is 1st in precedence.
    ///
    /// Function parameters:
    /// 1. CommandT (This should be the `self` parameter. As such it needs to match the Command Type the function is being called on.)
    /// 2. Writer (This is the Writer that will be written to.)
    /// 3. Allocator (This does not have to be used within the function, but must be supported in case it's needed. If `null` is passed, this function was called at Comptime.)
    global_help_fn: ?*const fn(anytype, anytype, ?mem.Allocator)anyerror!void = null,
    /// A custom Usage function to override the default `usage()` function globally for ALL Command instances of this custom Command Type.
    /// This function is 1st in precedence.
    ///
    /// Function parameters:
    /// 1. CommandT (This should be the `self` parameter. As such it needs to match the Command Type the function is being called on.)
    /// 2. Writer (This is the Writer that will be written to.)
    /// 3. Allocator (This does not have to be used within the function, but must be supported in case it's needed. If `null` is passed, this function was called at Comptime.)
    global_usage_fn: ?*const fn(anytype, anytype, ?mem.Allocator)anyerror!void = null,

    /// Help Category Order.
    /// The order that Help Categories will be written when writing a Help Message.
    help_category_order: []const HelpCategory = &.{ .prefix, .usage, .header, .aliases, .examples, .commands, .options, .values },
    /// Automatically flush the provided Writer on `usage()` and `help()` calls.
    auto_flush: bool = true,

    /// Indent string used for Usage/Help formatting.
    /// Note, this will be used as the default across all Argument Types,
    /// but it can be overriden in the Option and Value Configs.
    indent_fmt: []const u8 = "    ",
    /// Group Title Format.
    /// Used for all Argument Type Groups.
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    /// 2. String (Indent)
    /// 3. String (Group Title)
    group_title_fmt: []const u8 = " {s}|{s}|\n",
    /// Group Separator string used for Help formatting.
    /// Used for all Argument Type Groups.
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    /// 2. String (Indent)
    group_sep_fmt: []const u8 = "{s}{s}\n",
    /// Help Format for the displayed Command
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    /// 2. String (Command Name)
    /// 3. String (Indent)
    /// 4. String (Command Description)
    help_header_fmt: []const u8 = 
        \\HELP:
        \\{s}COMMAND: {s}
        \\
        \\{s}DESCRIPTION: {s}
        \\
        \\
    ,
    /// Examples Header Format
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    examples_header_fmt: []const u8 = "{s}EXAMPLE(S):\n",
    /// Alias List Format for the displayed Command
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    /// 2. Format (Aliases)
    /// Note, there will be curly-brackets `{}` surrounding the list due to how Zig handles printing `[]const []const u8`.
    cmd_alias_fmt: []const u8 = 
        \\{s}ALIAS(ES): {f}
        \\
        \\
    ,
    /// Usage Header Format
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    /// 2. String (Command)
    usage_header_fmt: []const u8 = 
        \\USAGE:
        \\{s}{s} 
    ,
    /// Sub Commands Help Title Format
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    subcmds_help_title_fmt: []const u8 = "{s}SUBCOMMANDS:\n",
    /// Options Help Title Format
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    opts_help_title_fmt: []const u8 = "{s}OPTIONS:\n",
    /// Values Help Title Format
    /// Must support the following format types in this order:
    /// 1. String (Indent)
    vals_help_title_fmt: []const u8 = "{s}VALUES:\n",
    /// Sub Commands Help Format.
    /// Must support the following format types in this order:
    /// 1. String (Command Name)
    /// 2. String (Command Description)
    subcmds_help_fmt: []const u8 = "{s}: {s}",
    /// Sub Commands Usage Format.
    /// Must support the following format types in this order:
    /// 1. String (Command Name)
    subcmds_usage_fmt: []const u8 = "{s}", 
    /// Sub Commands Alias List Format.
    /// Must support the following format types in this order:
    /// 1. Format (Aliases)
    /// Note, there will be curly-brackets `{}` surrounding the list due to how Zig handles printing `[]const []const u8`.
    subcmd_alias_fmt: []const u8 = "[alias(es): {f}]",
    /// Example Format
    /// Must support the following format types in this order:
    /// 1. String (Example)
    example_fmt: []const u8 = "{s}",

    /// The Default Max Number of Arguments for Commands, Options, and Values individually.
    /// This is used for both `init()` and `from()` but can be overwritten for the latter.
    max_args: u8 = 25,
    /// Include tracking of Argument Indices.
    /// If not included, this feature wil be `void`ed to reduce binary size.
    include_arg_indices: bool = true,
    /// Include Examples in Help Messages.
    /// If not included, this feature wil be `void`ed to reduce binary size.
    include_examples: bool = true,

    /// During parsing, mandate that a Sub Command be used with a Command if one is available.
    /// This will not include Usage/Help Commands.
    /// This can be overwritten on individual Commands using the `Command.Custom.sub_cmds_mandatory` field.
    global_sub_cmds_mandatory: bool = true,
    /// During parsing, mandate that all Values for a Command must be filled, otherwise error out.
    /// This should generally be set to `true`. Prefer to use Options over Values for Arguments that are not mandatory.
    /// This can be overwritten on individual Commands using the `Command.Custom.vals_mandatory` field.
    global_vals_mandatory: bool = true,
    /// Allow Inheritable Options.
    /// These are Options with the `inheritable` flag set that can be accessed from sub-Commands of their Parent Command.
    global_allow_inheritable_opts: bool = true,
    /// During parsing, mandate that Command instances of this Command Type, and their aliases, must be used in a case-sensitive manner.
    /// This will also affect Command Validation, but will NOT affect Tab-Completion.
    global_case_sensitive: bool = true,
    /// During parsing, allow Abbreviated Command Names. (i.e. 'com' working for 'command')
    /// This is seen in programs like `ip` on Linux, but may not be ideal in every use case.
    /// Note, this does not check for uniqueness and will simply match on the first Command matching the abbreviation.
    allow_abbreviated_cmds: bool = false,
    /// The minimum length for an Abbreviated Command Name.
    abbreviated_min_len: u16 = 3,


    /// Help Categories.
    pub const HelpCategory = enum{
        /// The `global_help_prefix` or `help_prefix`.
        prefix,
        /// The `usage()` function which can be overwritten.
        usage,
        /// The `help_header_fmt`.
        header,
        /// The Command's Aliases.
        aliases,
        /// The Command's Examples.
        examples,
        /// The Command's sub-Commands.
        commands,
        /// The Command's Options.
        options,
        /// The Command's Values.
        values,
    };

    /// Configuration for `optimized()`.
    pub const OptimizeConfig = struct{
        /// Set all `_fmt` fields to `""`.
        /// This is useful for trimming down the binary size if Cova's Usage/Help functionality isn't being used.
        no_formats: bool = true,
        /// Remove the following features by setting them to `void`:
        /// - `include_arg_indices`
        /// - `include_examples`
        remove_features: bool = true,
    };

    /// Return a CommandConfig that is optimized for smaller binary sizes.
    pub fn optimized(optimize_config: OptimizeConfig) @This() {
        var config: @This() = .{
            .include_arg_indices = !optimize_config.remove_features,
            .include_examples = !optimize_config.remove_features,
        };
        config.opt_config = Option.Config.optimized(OptimizeConfig, optimize_config);
        config.val_config = Value.Config.optimized(OptimizeConfig, optimize_config);
        if (optimize_config.no_formats) {
            inline for (@typeInfo(@This()).@"struct".field_names) |field_name| {
                if (mem.endsWith(u8, field_name, "_fmt")) @field(config, field_name) = "";
            }
        }
        const conf = config;
        return conf;
    }
};

/// Create a Command Type with the Base (default) configuration.
pub fn Base() type { return Custom(.{}); }

/// Create a Custom Command Type from the provided Config (`config`).
pub fn Custom(comptime config: Config) type {
    return struct {
        /// Value Config Setup
        const val_config = valConfig: {
            var setup_val_config = config.val_config;
            setup_val_config.CommandT = @This();
            setup_val_config.indent_fmt = setup_val_config.indent_fmt orelse config.indent_fmt;
            const setup_val_config_out = setup_val_config;
            break :valConfig setup_val_config_out;
        };
        /// Option Config Setup
        const opt_config = optConfig: {
            var setup_opt_config = config.opt_config;
            setup_opt_config.CommandT = @This();
            setup_opt_config.val_config = val_config;
            setup_opt_config.indent_fmt = setup_opt_config.indent_fmt orelse config.indent_fmt;
            const setup_opt_config_out = setup_opt_config;
            break :optConfig setup_opt_config_out;
        };
        /// The Custom Option type to be used by this Custom Command type.
        pub const OptionT = Option.Custom(opt_config);
        /// The Custom Value type to be used by this Custom Command type.
        pub const ValueT = Value.Custom(val_config);

        /// Custom Help Function.
        /// Check (`Command.Config`) for details.
        pub const global_help_fn = config.global_help_fn;
        /// Custom Usage Function.
        /// Check (`Command.Config`) for details.
        pub const global_usage_fn = config.global_usage_fn;

        /// Help Category Order.
        /// Check (`Command.Config`) for details.
        pub const help_category_order = config.help_category_order;
        /// Automatically flush the provided Writer for `usage()` and `help()` calls.
        pub const auto_flush = config.auto_flush;

        /// Group Title Format.
        /// Check (`Command.Config`) for details.
        pub const group_title_fmt = config.group_title_fmt;
        /// Group Separator Format.
        /// Check (`Command.Config`) for details.
        pub const group_sep_fmt = config.group_sep_fmt;
        /// Indent Format.
        /// Check (`Command.Config`) for details.
        pub const indent_fmt = config.indent_fmt;
        /// Help Header Format.
        /// Check (`Command.Config`) for details.
        pub const help_header_fmt = config.help_header_fmt;
        /// Alias List Header Format.
        /// Check (`Command.Config`) for details.
        pub const cmd_alias_fmt = config.cmd_alias_fmt;
        /// Usage Header Format.
        /// Check (`Command.Config`) for details.
        pub const usage_header_fmt = config.usage_header_fmt;
        /// Examples Header Format.
        /// Check (`Command.Config`) for details.
        pub const examples_header_fmt = config.examples_header_fmt;
        /// Sub Commands Help Title Format.
        /// Check (`Command.Config`) for details.
        pub const subcmds_help_title_fmt = config.subcmds_help_title_fmt;
        /// Options Help Title Format.
        /// Check (`Command.Config`) for details.
        pub const opts_help_title_fmt = config.opts_help_title_fmt;
        /// Value Help Title Format.
        /// Check (`Command.Config`) for details.
        pub const vals_help_title_fmt = config.vals_help_title_fmt;
        /// Sub Commands Help Format.
        /// Check (`Command.Config`) for details.
        pub const subcmds_help_fmt = config.subcmds_help_fmt;
        /// Sub Commands Usage Format.
        /// Check (`Command.Config`) for details.
        pub const subcmds_usage_fmt = config.subcmds_usage_fmt;
        /// Sub Commands Alias List Format.
        /// Check (`Command.Config`) for details.
        pub const subcmd_alias_fmt = config.subcmd_alias_fmt;
        /// Example List Format.
        /// Check (`Command.Config`) for details.
        pub const example_fmt = config.example_fmt;
        /// Global Help Prefix.
        /// Check (`Command.Config`) for details.
        pub const global_help_prefix = config.global_help_prefix;
        /// Max Args.
        /// Check (`Command.Config`) for details.
        pub const max_args = config.max_args;
        /// Include Argument Indices.
        /// Check (`Command.Config`) for details.
        pub const include_arg_indices = config.include_arg_indices;
        /// Include Examples.
        /// Check (`Command.Config`) for details.
        pub const include_examples = config.include_examples;
        /// Allow Abbreviated Commands.
        /// Check (`Command.Config`) for details.
        pub const allow_abbreviated_cmds = config.allow_abbreviated_cmds;
        /// The minimum length for an Abbreviated Command Name.
        /// Check (`Command.Config`) for details.
        pub const abbreviated_min_len = config.abbreviated_min_len;


        /// The Root Allocator for this Command.
        /// This is the Allocator provided to `init()`.
        /// 
        /// **Internal Use.**
        _root_alloc: ?mem.Allocator = null,
        /// The Arena Allocator for this Command.
        /// This is created by wrapping the Root Allocator provided to `init()`.
        /// 
        /// **Internal Use.**
        _arena: ?heap.ArenaAllocator = null,
        /// The Allocator for this Command.
        /// This is set using `init()`.
        ///
        /// **Internal Use.**
        _alloc: ?mem.Allocator = null,
        /// The Runtime State of this Command, allocated during `init()`.
        ///
        /// **Internal Use.** Accessible via `argIdx()` and `subCmd()`.
        _state: ?*State = null,

        /// Command Groups.
        /// These groups are used for organizing sub-Commands in Help messages and other Generated docs.
        cmd_groups: ?[]const []const u8 = null,
        /// Command Group of this Command.
        /// This must line up with one of the Command Groups in the `cmd_groups` of the parent Command or it will be ignored.
        /// This can be Validated using `ValidateConfig.check_arg_groups`.
        cmd_group: ?[]const u8 = null,
        /// Option Groups.
        /// These groups are used for organizing Options in Help messages and other Generated docs.
        opt_groups: ?[]const []const u8 = null,
        /// Value Groups.
        /// These groups are used for organizing Values in Help messages and other Generated docs.
        val_groups: ?[]const []const u8 = null,

        /// The list of Sub Commands this Command can take.
        sub_cmds: ?[]const @This() = null,
        /// The Parent Command of this Command.
        /// This will be filled in during Initialization.
        parent_cmd: ?*const @This() = null,

        /// The list of Options this Command can take.
        opts: ?[]const OptionT = null,
        /// The list of Values this Command can take.
        vals: ?[]const ValueT = null,

        /// The Name of this Command for user identification and Usage/Help messages.
        name: []const u8,
        /// A list of Alias Names for this Command that can be used in place of `name`.
        alias_names: ?[]const []const u8 = null,
        /// The Prefix message used immediately before a Usage/Help message is displayed.
        help_prefix: []const u8 = global_help_prefix,
        /// The Description of this Command for Usage/Help messages.
        description: []const u8 = "",
        /// An optional Verbose Description for this Command.
        //verbose_description: ?[]const u8 = null,
        /// Hide thie Command from Usage/Help messages.
        hidden: bool = false,
        examples: if (include_examples) ?[]const []const u8 else void = if (include_examples) null else {},

        /// During parsing, mandate that a Sub Command be used with this Command if one is available.
        /// Note, this will not include Usage/Help Commands.
        sub_cmds_mandatory: bool = config.global_sub_cmds_mandatory,
        /// During parsing, mandate that Options in the provided Option Groups be used.
        /// This is a SUBSET of the `opt_groups`.
        mandatory_opt_groups: ?[]const []const u8 = null,
        /// During parsing, mandate that all Values for this Command must be filled, otherwise error out.
        /// This should generally be set to `true`. Prefer to use Options over Values for Arguments that are not mandatory.
        vals_mandatory: bool = config.global_vals_mandatory,
        /// Allows this Command to inherit Options 
        allow_inheritable_opts: bool = config.global_allow_inheritable_opts,
        /// During parsing, mandate that THIS Command, and its aliases, must be used in a case-sensitive manner.
        /// This will NOT affect Command Validation nor Tab-Completion.
        case_sensitive: bool = config.global_case_sensitive,

        /// This Command Type
        const CmdT = @This();
        /// Parse State
        pub const State = struct {
            /// The Argument Index of this Command which is determined during parsing.
            ///
            /// *This should be Read-Only for library users.*
            arg_idx: if (include_arg_indices) ?u8 else void = if (include_arg_indices) null else {},
            /// The Sub Command assigned to this Command during Parsing, if any.
            ///
            /// *This should be Read-Only for library users.*
            sub_cmd: ?*const CmdT = null,

            pub const default: @This() = .{};
        };

        /// Config for Getting Options and Values.
        pub const GetConfig = struct{
            /// An optional Argument Group to filter the returned Options or Values.
            arg_group: ?[]const u8 = null,
            /// A filter for the status of an Option or Value
            status: StatusFilter = .set_or_default,

            pub const StatusFilter = enum {
                set,
                set_or_default,
                all,
            };
        };

        /// Argument Groups Types for `checkGroup()`.
        pub const ArgumentGroupType = enum{
            all,
            command,
            option,
            value,
        };
        /// Check if an Argument from a specific Argument Group was used.
        pub fn checkArgGroup(self: @This(), ArgGroupT: ArgumentGroupType, arg_group: []const u8) bool {
            if (utils.indexOfEql(ArgumentGroupType, &.{ .command, .all }, ArgGroupT)) |_| checkCmdGroup: {
                const sub_cmd = self.subCmd() orelse break :checkCmdGroup;
                const sub_cmd_group = sub_cmd.cmd_group orelse break :checkCmdGroup;
                if (mem.eql(u8, sub_cmd_group, arg_group)) //
                    return true;
            }
            if (utils.indexOfEql(ArgumentGroupType, &.{ .option, .all }, ArgGroupT)) |_| checkOptGroup: {
                const check_opts = self.getOpts(.{ .arg_group = arg_group }) catch break :checkOptGroup;
                if (check_opts.count() > 0) //
                    return true;
            }
            if (utils.indexOfEql(ArgumentGroupType, &.{ .value, .all }, ArgGroupT)) |_| checkValGroup: {
                const check_vals = self.getVals(.{ .arg_group = arg_group }) catch break :checkValGroup;
                if (check_vals.count() > 0) //
                    return true;
            }
            return false;
        }

        /// Get this Command's Runtime State.
        pub fn state(self: *const @This(), comptime mutable: bool) if (mutable) error{CommandNotInitialized}!*State else *const State {
            if (self._state) |cmd_state| //
                return cmd_state
            else if (mutable) //
                return error.CommandNotInitialized
            else //
                return &State.default;
        }

        /// Set the Argument Index of this Command.
        pub fn setArgIdx(self: *const @This(), arg_idx: u8) error{CommandNotInitialized}!void {
            if (!include_arg_indices) //
                return;
            const cmd_state = try self.state(true);
            cmd_state.arg_idx = arg_idx;
        }
        /// Get the Argument Index of this Command.
        pub fn argIdx(self: *const @This()) if (include_arg_indices) ?u8 else void {
            return self.state(false).arg_idx;
        }

        /// Set the active Sub Command for this Command.
        pub fn setSubCmd(self: *const @This(), set_cmd: *const @This()) error{CommandNotInitialized}!void {
            const cmd_state = try self.state(true);
            cmd_state.sub_cmd = set_cmd;
        }
        /// Get a reference to the Sub Command of this Command that matches the provided Name (`cmd_name`).
        pub fn subCmd(self: *const @This()) ?*const @This() {
            return self.state(false).sub_cmd;
        }
        /// Get a reference to the Sub Command of this Command that matches the provided Name (`cmd_name`).
        pub fn getSubCmd(self: *const @This(), cmd_name: []const u8) ?*const @This() {
            if (self.sub_cmds == null) //
                return null;
            for (self.sub_cmds.?[0..]) |*cmd| {
                if (mem.eql(u8, cmd.name, cmd_name)) //
                    return cmd;
            }
            return null;
        }
        /// Check if the active Sub Command of this Command has the provided Name (`cmd_name`).
        /// This is useful for analyzing Commands that DO NOT have Sub Commands that need to be subsequently analyzed.
        pub fn checkSubCmd(self: *const @This(), cmd_name: []const u8) bool {
            return //
                if (self.subCmd()) |cmd| mem.eql(u8, cmd.name, cmd_name) //
                else false;
        }
        /// Returns the active Sub Command of this Command if it matches the provided Name (`cmd_name`). 
        /// This is useful for analyzing Commands that DO have Sub Commands that need to be subsequently analyzed.
        pub fn matchSubCmd(self: *const @This(), cmd_name: []const u8) ?*const @This() {
            return //
                if (self.checkSubCmd(cmd_name)) self.subCmd().? //
                else null;
        }

        /// Gets a StringHashMap of the Options from this Command that have a set Value using its initialization Allocator.
        /// Memory is owned by this Command's Allocator. Look at the `...Alloc()` version of this method to use a different Allocator.
        pub fn getOpts(self: *const @This(), get_config: GetConfig) !StringHashMap(OptionT) {
            const alloc = self._alloc orelse return error.CommandNotInitialized;
            return self.getOptsAlloc(alloc, get_config);
        }
        /// Gets a StringHashMap of the Options from this Command that have a set Value using the provided Allocator (`alloc`).
        pub fn getOptsAlloc(self: *const @This(), alloc: mem.Allocator, get_config: GetConfig) !StringHashMap(OptionT) {
            if (self.opts == null) //
                return error.NoOptionsInCommand;
            var map: StringHashMap(OptionT) = .empty;
            errdefer map.deinit(alloc);
            for (self.opts.?) |opt| {
                checkGroup: {
                    const conf_group = get_config.arg_group orelse break :checkGroup;
                    const opt_group = opt.opt_group orelse continue;
                    if (!mem.eql(u8, conf_group, opt_group)) //
                        continue;
                }
                switch (get_config.status) {
                    .set => if (!opt.val.isSet()) continue,
                    .set_or_default => if (!opt.val.isSet() and !opt.val.hasDefault()) continue,
                    else => {},
                }
                try map.put(alloc, opt.name, opt);
            }
            return map;
        }
        /// Config for Checking or Matching multiple Options from this Command.
        pub const OptionsCheckConfig = struct{
            /// The type of Boolean Logic to be used when checking or matching Options.
            logic: CheckLogic = .OR,
            /// The maximum number of Options allowed for XOR Logic.
            /// This technically breaks from actual XOR Logic, but allows a specific number of Options to be checked or matched.
            xor_max: u8 = 1,
            /// An optional Option Group to filter Checks/Matches.
            opt_group: ?[]const u8 = null,

            /// Boolean Logic types for checking/matching Options.
            pub const CheckLogic = enum{
                /// All Options from the provided list must be set.
                AND,
                /// At least one Option from the provided list must be set.
                OR,
                /// Exactly `xor_mx` number of Options from the provided list must be set.
                XOR,
            };
        };
        /// Check if certain Options (`opt_names`) of this Command have been set using the provided OptionsCheckConfig (`check_config`).
        pub fn checkOpts(self: *const @This(), opt_names: []const []const u8, check_config: OptionsCheckConfig) bool {
            const cmd_opts = self.opts orelse return false;
            var logic_flag = false;
            var opts_count: u8 = 0;
            for (cmd_opts) |opt| {
                checkGroup: {
                    const conf_group = check_config.opt_group orelse break :checkGroup;
                    const opt_group = opt.opt_group orelse continue;
                    if (!mem.eql(u8, conf_group, opt_group)) //
                        continue;
                }
                _ = utils.indexOfEql([]const u8, opt_names, opt.name) orelse continue;
                if (!opt.val.isSet()) //
                    continue;
                opts_count += 1;
                switch (check_config.logic) {
                    .AND => {
                        if (opts_count == opt_names.len) {
                            logic_flag = true;
                            break;
                        }
                    },
                    .OR => logic_flag = true,
                    .XOR => {
                        if (opts_count > check_config.xor_max) {
                            logic_flag = false;
                            break;
                        }
                        logic_flag = true;
                    },
                }
            }
            return logic_flag;
        }
        /// Returns a slice of Options `[]OptionT` Matching the given Options list (`opt_names`) and rules provided in the OptionCheckConfig (`check_config`).
        /// This implementation uses this Command's initialization Allocator to allocate the OptionT slice.
        pub fn matchOpts(self: *const @This(), opt_names: []const []const u8, check_config: OptionsCheckConfig) ![]OptionT {
            const alloc = self._alloc orelse return error.CommandNotInitialized;
            return self.matchOptsAlloc(opt_names, alloc, check_config);
        }
        /// Returns a slice of Options `[]OptionT` Matching the given Options list (`opt_names`) and rules provided in the OptionCheckConfig (`check_config`).
        /// This implementation uses the provided Allocator (`alloc`) to allocate the OptionT slice.
        pub fn matchOptsAlloc(self: *const @This(), opt_names: []const []const u8, alloc: mem.Allocator, check_config: OptionsCheckConfig) ![]OptionT {
            const cmd_opts = self.opts orelse return error.NoOptionsInCommand;
            var opts_list: ArrayList(OptionT) = .empty;
            errdefer opts_list.deinit(alloc);
            var logic_flag = false;
            for (cmd_opts) |opt| {
                checkGroup: {
                    const conf_group = check_config.opt_group orelse break :checkGroup;
                    const opt_group = opt.opt_group orelse continue;
                    if (!mem.eql(u8, conf_group, opt_group)) continue;
                }
                _ = utils.indexOfEql([]const u8, opt_names, opt.name) orelse continue;
                if (!opt.val.isSet()) //
                    continue;
                try opts_list.append(alloc, opt);
                switch (check_config.logic) {
                    .AND => {
                        if (opts_list.items.len == opt_names.len) {
                            logic_flag = true;
                            break;
                        }
                    },
                    .OR => logic_flag = true,
                    .XOR => {
                        if (opts_list.items.len > check_config.xor_max) {
                            logic_flag = false;
                            break;
                        }
                        logic_flag = true;
                    },
                }
            }
            if (!logic_flag) {
                return switch (check_config.logic) {
                    .AND => error.MatchOptionLogicFailAND,
                    .OR => error.MatchOptionLogicFailOR,
                    .XOR => error.MatchOptionLogicFailXOR,
                };
            }
            return try opts_list.toOwnedSlice(alloc);
        }
        /// Gets a slice of all Inheritable Options from this Command and recursively upward through all Parent Commands using the provided Allocator (`alloc`).
        /// Memory is owned by this Command's Allocator. Look at the `...Alloc()` version of this method to use a different Allocator.
        pub fn inheritableOpts(self: *const @This()) ![]OptionT {
            const alloc = self._alloc orelse return error.CommandNotInitialized;
            return self.inheritableOptsAlloc(alloc);
        }
        /// Gets a slice of all Inheritable Options from this Command and recursively upward through all Parent Commands.
        pub fn inheritableOptsAlloc(self: *const @This(), alloc: mem.Allocator) ![]OptionT {
            var opts_list: ArrayList(OptionT) = .empty;
            errdefer opts_list.deinit(alloc);
            if (self.opts) |opts| {
                for (opts) |opt| {
                    if (opt.inheritable) //
                        try opts_list.append(alloc, opt);
                }
            }
            if (self.parent_cmd) |parent| //
                try (opts_list.appendSlice(alloc, try parent.inheritableOptsAlloc(alloc)));
            return try opts_list.toOwnedSlice(alloc);
        }

        /// Gets a StringHashMap of this Command's Values using its initialization Allocator.
        /// Memory is owned by this Command's Allocator. Look at the `...Alloc()` version of this method to use a different Allocator.
        pub fn getVals(self: *const @This(), get_config: GetConfig) !StringHashMap(ValueT) {
            const alloc = self._alloc orelse return error.CommandNotInitialized;
            return self.getValsAlloc(alloc, get_config);
        }
        /// Gets a StringHashMap of this Command's Values using the provided Allocator (`alloc`).
        pub fn getValsAlloc(self: *const @This(), alloc: mem.Allocator, get_config: GetConfig) !StringHashMap(ValueT) {
            if (self.vals == null) //
                return error.NoValuesInCommand;
            var map: StringHashMap(ValueT) = .empty;
            errdefer map.deinit(alloc);
            for (self.vals.?) |val| {
                checkGroup: {
                    const conf_group = get_config.arg_group orelse break :checkGroup;
                    const val_group = val.valGroup() orelse continue;
                    if (!mem.eql(u8, conf_group, val_group)) //
                        continue;
                }
                switch (get_config.status) {
                    .set => if (!val.isSet()) continue,
                    .set_or_default => if (!val.isSet() and !val.hasDefault()) continue,
                    else => {},
                }
                try map.put(alloc, val.name(), val);
            }
            return map;
        }

        /// Check if a Flag (`flag_name`) has been set on this Command as a Command, Option, or Value.
        /// This is particularly useful for checking if Help or Usage has been called.
        pub fn checkFlag(self: *const @This(), flag_name: []const u8) bool {
            return ( //
                (self.subCmd() != null and mem.eql(u8, self.subCmd().?.name, flag_name)) or //
                checkOpt: {
                    if (self.opts != null) {
                        for (self.opts.?) |opt| {
                            if ( //
                                mem.eql(u8, opt.name, flag_name) and  //
                                mem.eql(u8, opt.val.childType(), "bool") and  //
                                opt.val.getAs(bool) catch false //
                            ) //
                                break :checkOpt true;
                        }
                    }
                    break :checkOpt false;
                } or //
                checkVal: {
                    if (self.vals != null) {
                        for (self.vals.?) |val| {
                            if ( //
                                mem.eql(u8, val.name(), flag_name) and //
                                mem.eql(u8, val.childType(), "bool") and //
                                val.getAs(bool) catch false //
                            ) //
                                break :checkVal true;
                        }
                    }
                    break :checkVal false;
                } //
            );
        }

        /// Creates the Help message for this Command and writes it to the provided Writer (`writer`).
        /// Check Command.Config for customization options.
        pub fn help(self: *const @This(), writer: *Io.Writer) !void {
            if (global_help_fn) |helpFn| //
                return helpFn(self, writer, self._alloc);
            const alloc = self._alloc orelse return error.CommandNotInitialized;
            for (help_category_order) |cat| {
                switch (cat) {
                    .prefix => try writer.print("{s}\n", .{ self.help_prefix }),
                    .usage => try self.usage(writer),
                    .header => {
                        try writer.print(help_header_fmt, .{ 
                            indent_fmt, self.name, 
                            indent_fmt, self.description 
                        });
                    },
                    .aliases => { 
                        if (self.alias_names) |aliases| //
                            try writer.print(cmd_alias_fmt, .{ indent_fmt, MultiSliceF{ .slices = aliases } }); 
                    },
                    .examples => showExamples: {
                        if (!include_examples) //
                            break :showExamples;
                        const examples = self.examples orelse break :showExamples;
                        try writer.print(examples_header_fmt, .{ indent_fmt });
                        for (examples) |example| {
                            try writer.print("{s}{s}", .{ indent_fmt, indent_fmt } );
                            try writer.print(example_fmt, .{ example });
                            try writer.print("\n", .{});
                        }
                        try writer.print("\n", .{});
                    },
                    .commands => if (self.sub_cmds) |sub_cmds| {
                        try writer.print(subcmds_help_title_fmt, .{ indent_fmt });
                        var cmd_map: StringArrayHashMap(@This()) = .empty;
                        defer cmd_map.deinit(alloc);
                        for (sub_cmds) |cmd| //
                            try cmd_map.put(alloc, cmd.name, cmd);
                        var remove_list: ArrayList([]const u8) = .empty;
                        defer remove_list.deinit(alloc);
                        if (self.cmd_groups) |groups| {
                            var need_other_title = false;
                            for (groups) |group| {
                                var need_title = true;
                                var cmd_iter = cmd_map.iterator();
                                cmdGroup: while (cmd_iter.next()) |cmd_entry| {
                                    const cmd = cmd_entry.value_ptr;
                                    if (cmd.hidden) {
                                        try remove_list.append(alloc, cmd.name);
                                        continue;
                                    }
                                    if (mem.eql(u8, cmd.cmd_group orelse continue :cmdGroup, group)) {
                                        if (need_title) {
                                            try writer.print(group_title_fmt, .{ indent_fmt, group });
                                            need_title = false;
                                            need_other_title = true;
                                        }
                                        try writer.print("{s}{s}", .{ indent_fmt, indent_fmt });
                                        try writer.print(subcmds_help_fmt, .{ cmd.name, cmd.description });
                                        if (cmd.alias_names) |aliases| {
                                            try writer.print("\n{s}{s}{s}", .{ indent_fmt, indent_fmt, indent_fmt });
                                            try writer.print(subcmd_alias_fmt, .{ MultiSliceF{ .slices = aliases } });
                                        }
                                        try writer.print("\n", .{});
                                        try remove_list.append(alloc, cmd.name);
                                    }
                                }
                                if (!need_title) //
                                    try writer.print(group_sep_fmt, .{ indent_fmt, indent_fmt });
                            }
                            if (need_other_title and remove_list.items.len < cmd_map.count()) //
                                try writer.print(group_title_fmt, .{ indent_fmt, "OTHER" });
                        }
                        for (remove_list.items) |rem_name| //
                            _ = cmd_map.orderedRemove(rem_name);
                        var cmd_iter = cmd_map.iterator();
                        while (cmd_iter.next()) |cmd_entry| {
                            const cmd = cmd_entry.value_ptr;
                            if (cmd.hidden) //
                                continue;
                            try writer.print("{s}{s}", .{ indent_fmt, indent_fmt });
                            try writer.print(subcmds_help_fmt, .{ cmd.name, cmd.description });
                            try writer.print("\n", .{});
                        }
                        try writer.print("\n", .{});
                    },
                    .options => if (self.opts) |opts| {
                        try writer.print(opts_help_title_fmt, .{ indent_fmt });
                        var opt_map: StringArrayHashMap(OptionT) = .empty;
                        defer opt_map.deinit(alloc);
                        for (opts) |opt| //
                            try opt_map.put(alloc, opt.name, opt);
                        var remove_list: ArrayList([]const u8) = .empty;
                        defer remove_list.deinit(alloc);
                        if (self.opt_groups) |groups| {
                            var need_other_title = false;
                            for (groups) |group| {
                                var need_title = true;
                                var opt_iter = opt_map.iterator();
                                optGroup: while (opt_iter.next()) |opt_entry| {
                                    const opt = opt_entry.value_ptr;
                                    if (opt.hidden) {
                                        try remove_list.append(alloc, opt.name);
                                        continue;
                                    }
                                    if (mem.eql(u8, opt.opt_group orelse continue :optGroup, group)) {
                                        if (need_title) {
                                            try writer.print(group_title_fmt, .{ indent_fmt, group });
                                            need_title = false;
                                            need_other_title = true;
                                        }
                                        try writer.print("{s}{s}", .{ indent_fmt, indent_fmt });
                                        try opt.help(writer);
                                        try writer.print("\n", .{});
                                        try remove_list.append(alloc, opt.name);
                                    }
                                }
                                if (!need_title) //
                                    try writer.print(group_sep_fmt, .{ indent_fmt, indent_fmt });
                            }
                            if (need_other_title and remove_list.items.len < opt_map.count()) //
                                try writer.print(group_title_fmt, .{ indent_fmt, "OTHER" });
                        }
                        for (remove_list.items) |rem_name| //
                            _ = opt_map.orderedRemove(rem_name);
                        var opt_iter = opt_map.iterator();
                        while (opt_iter.next()) |opt_entry| {
                            const opt = opt_entry.value_ptr;
                            if (opt.hidden) //
                                continue;
                            try writer.print("{s}{s}", .{ indent_fmt, indent_fmt });
                            try opt.help(writer);
                            try writer.print("\n", .{});
                        }
                        try writer.print("\n", .{});
                    },
                    .values => if (self.vals) |vals| {
                        try writer.print(vals_help_title_fmt, .{ indent_fmt });
                        var val_map: StringArrayHashMap(ValueT) = .empty;
                        defer val_map.deinit(alloc);
                        for (vals) |val| //
                            try val_map.put(alloc, val.name(), val);
                        var remove_list: ArrayList([]const u8) = .empty;
                        defer remove_list.deinit(alloc);
                        if (self.val_groups) |groups| {
                            var need_other_title = false;
                            for (groups) |group| {
                                var need_title = true;
                                var val_iter = val_map.iterator();
                                valGroup: while (val_iter.next()) |val_entry| {
                                    const val = val_entry.value_ptr;
                                    if (mem.eql(u8, val.valGroup() orelse continue :valGroup, group)) {
                                        if (need_title) {
                                            try writer.print(group_title_fmt, .{ indent_fmt, group });
                                            need_title = false;
                                            need_other_title = true;
                                        }
                                        try writer.print("{s}{s}", .{ indent_fmt, indent_fmt });
                                        try val.help(writer);
                                        try writer.print("\n", .{});
                                        try remove_list.append(alloc, val.name());
                                    }
                                }
                                if (!need_title) //
                                    try writer.print(group_sep_fmt, .{ indent_fmt, indent_fmt });
                            }
                            if (need_other_title and remove_list.items.len < val_map.count()) //
                                try writer.print(group_title_fmt, .{ indent_fmt, "OTHER" });
                        }
                        for (remove_list.items) |rem_name| //
                            _ = val_map.orderedRemove(rem_name);
                        var val_iter = val_map.iterator();
                        while (val_iter.next()) |val_entry| {
                            const val = val_entry.value_ptr;
                            try writer.print("{s}{s}", .{ indent_fmt, indent_fmt });
                            try val.help(writer);
                            try writer.print("\n", .{});
                        }
                        try writer.print("\n", .{});
                    },
                 }
            }
            if (auto_flush) //
                try writer.flush();
        }

        /// Creates the Usage message for this Command and writes it to the provided Writer (`writer`).
        pub fn usage(self: *const @This(), writer: *Io.Writer) !void {
            if (global_usage_fn) |usageFn| //
                return usageFn(self, writer, self._alloc);
            try writer.print(usage_header_fmt, .{ indent_fmt, self.name });
            if (self.opts) |opts| {
                var post_sep: []const u8 = " | ";
                var hidden_count: u8 = 0;
                for (opts, 0..) |opt, idx| {
                    if (opt.hidden) {
                        hidden_count += 1;
                        continue;
                    }
                    try opt.usage(writer);
                    if (idx == opts.len - 1) post_sep = "";
                    try writer.print("{s}", .{ post_sep });
                }
                if (hidden_count < opts.len) //
                    try writer.print("\n{s}{s} ", .{ indent_fmt, self.name });
            }
            if (self.vals) |vals| {
                var post_sep: []const u8 = " | ";
                for (vals, 0..) |val, idx| {
                    try val.usage(writer);
                    if (idx == vals.len - 1) post_sep = "";
                    try writer.print("{s}", .{ post_sep });
                }
                try writer.print("\n{s}{s} ", .{ indent_fmt, self.name });
            }
            if (self.sub_cmds) |cmds| {
                var post_sep: []const u8 = " | ";
                for (cmds, 0..) |cmd, idx| {
                    if (cmd.hidden) continue;
                    try writer.print(subcmds_usage_fmt, .{ cmd.name });
                    if (idx == cmds.len - 1) post_sep = "";
                    try writer.print("{s}", .{ post_sep });
                }
            }
            try writer.print("\n\n", .{});
            if (auto_flush) //
                try writer.flush();
        }

        /// Check if Usage or Help have been set and call their respective methods.
        /// Output will be written to the provided Writer (`writer`).
        pub fn checkUsageHelp(self: *const @This(), writer: *Io.Writer) !bool {
            if (self.checkFlag("usage")) {
                try self.usage(writer);
                return true;
            }
            if (self.checkFlag("help")) {
                try self.help(writer);
                return true;
            }
            return false;
        }

        /// Config for creating Commands from Structs using `from()`.
        pub const FromConfig = struct {
            /// Ignore incompatible Types.
            ignore_incompatible: bool = true,
            /// Ignore prefix.
            /// Any Field that matches this prefix will not be converted in to an Argument Type.
            /// Setting this to `null` will disable prefix checks.
            ignore_prefix: ?[]const u8 = "_",
            /// Ignore the first field or parameter.
            /// This is particularly useful when converting a Function that has a `self` parameter.
            ignore_first: bool = false,
            /// Convert underscores '_' to dashes '-' in field names.
            /// Be sure to set the counterpart to this flag in the `ToConfig` if this Command will be converted back to a Struct or Union.
            convert_syntax: bool = true,
            /// Attempt to create Short Options.
            /// This will attempt to make a short option name from the first letter of the field name in lowercase then uppercase, 
            /// sequentially working through each next letter if the previous one has already been used. 
            /// (Note, user must deconflict for 'u' and 'h' if using auto-generated Usage/Help Options.)
            attempt_short_opts: bool = true,
            /// A list of Option Short Names to Exclude if attempting to create Short Options.
            excluded_short_opts: []const u8 = &.{ 'u', 'h' },
            /// Convert Fields with default values to Options instead of Values.
            /// There's a corresponding field in the `ToConfig`.
            default_val_opts: bool = false,
            /// A Name for the Command.
            /// A null value will default to the Type name of the Struct.
            cmd_name: ?[]const u8 = null,
            /// A list of Alias Names for this Command.
            cmd_alias_names: ?[]const []const u8 = null,
            /// A Description for the Command.
            cmd_description: []const u8 = "",
            /// Example(s) for the Command.
            cmd_examples: if (include_examples) ?[]const []const u8 else void = if (include_examples) null else {},
            /// A Help Prefix for the Command.
            cmd_help_prefix: []const u8 = global_help_prefix,
            /// Command Groups for this Command
            cmd_groups: ?[]const []const u8 = null,
            /// Command Group for this Command.
            cmd_group: ?[]const u8 = null,
            /// Hide this Command.
            cmd_hidden: bool = false,
            /// Descriptions of the Command's Arguments (Sub Commands, Options, and Values).
            /// When converting a Struct or Union, these Descriptions will be used across this Command and all of its sub-Commands.
            /// When converting a Function, these Argument Names and Descriptions will be used for this Command only (no sub-Commands).
            /// Note, for Functions, the Argument Names and Descriptions must be given in the proper Parameter order.
            ///
            /// Format: `.{ "argument_name", "Description of the Argument." }`
            sub_descriptions: []const struct { []const u8, []const u8 } = &.{ .{ "__nosubdescriptionsprovided__", "" } },
            /// During parsing, mandate that a Sub Command be used with a Command if one is available.
            /// This will not include Usage/Help Commands.
            sub_cmds_mandatory: bool = config.global_sub_cmds_mandatory,
            /// During parsing, mandate that all Values for a Command must be filled, otherwise error out.
            /// This should generally be set to `true`. Prefer to use Options over Values for Arguments that are not mandatory.
            vals_mandatory: bool = config.global_vals_mandatory,
            /// During parsing, mandate that THIS Command, and its aliases, must be used in a case-sensitive manner.
            /// This will NOT affect Command Validation nor Tab-Completion.
            case_sensitive: bool = config.global_case_sensitive,
            /// Max number of Sub Commands.
            max_cmds: u8 = max_args,
            /// Max number of Options.
            max_opts: u8 = max_args,
            /// Max number of Values.
            max_vals: u8 = max_args,
        };
        
        /// Create a Command from the provided Type (`FromT`).
        /// The provided Type must be a Comptime-known Function, Struct, or Union.
        pub fn from(comptime FromT: type, comptime from_config: FromConfig) @This() {
            const from_info = @typeInfo(FromT);
            return switch (from_info) {
                .@"fn" => fromFn(FromT, from_config),
                .@"struct", .@"union" => fromStructOrUnion(FromT, from_config),
                else => @compileError("The provided type '" ++ @typeName(FromT) ++ "' must be a Function, Struct, or Union."),
            };
        }

        /// Create a Command from the provided Struct (`FromStruct`).
        /// The provided Struct must be Comptime-known.
        ///
        /// Field Types are converted as follows:
        /// - Functions, Structs, Unions = Commands
        /// - Valid Values = Single-Values (Valid Values can be found under `Value.zig/Generic`.)
        /// - Valid Optionals = Single-Options (Valid Optionals are nullable versions of Valid Values.)
        /// - Arrays of Valid Values = Multi-Values
        /// - Arrays of Valid Optionals = Multi-Options
        pub fn fromStructOrUnion(comptime FromT: type, comptime from_config: FromConfig) @This() {
            const from_info = @typeInfo(FromT);
            if (from_info != .@"struct" and from_info != .@"union") //
                @compileError("Provided Type is not a Struct or Union.");
            var from_cmds_buf: [from_config.max_cmds]@This() = undefined;
            const from_cmds = from_cmds_buf[0..];
            var cmds_idx: u8 = 0;
            var from_opts_buf: [from_config.max_opts]OptionT = undefined;
            const from_opts = from_opts_buf[0..];
            var opts_idx: u8 = 0;
            var short_names_buf: [from_config.max_opts]u8 = undefined;
            const short_names = short_names_buf[0..];
            var short_idx: u8 = 0;
            var from_vals_buf: [from_config.max_vals]ValueT = undefined;
            const from_vals = from_vals_buf[0..];
            var vals_idx: u8 = 0;
            // TODO: Make this a nullable field and just use null conditional syntax for adding descriptions below.
            const arg_descriptions = StaticStringMap([]const u8).initComptime(from_config.sub_descriptions);
            const fields = ValueT.TypeComponent.compList(FromT);
            const start_idx = //
                if (from_config.ignore_first) 1 //
                else 0;
            inline for (fields[start_idx..]) |field| {
                if (from_config.ignore_prefix) |prefix| {
                    if (field.name.len > prefix.len and mem.eql(u8, field.name[0..prefix.len], prefix)) //
                        continue;
                }
                var arg_name_buf: [field.name.len]u8 = field.name[0..].*;
                const arg_name = argName: {
                    if (!from_config.convert_syntax) //
                        break :argName field.name;
                    _ = mem.replace(u8, field.name[1..], "_", "-", arg_name_buf[1..]);
                    const arg_name_out = arg_name_buf;
                    break :argName arg_name_out[0..];
                };
                const arg_description = arg_descriptions.get(field.name);
                // Handle Argument Types.
                const FieldT = field.T.?;
                switch (FieldT) {
                    @This() => {
                        if (field.defaultValue(@This())) |default| {
                            from_cmds[cmds_idx] = default;
                            cmds_idx += 1;
                            continue;
                        }
                    },
                    OptionT => {
                        if (field.defaultValue(OptionT)) |default| {
                            from_opts[opts_idx] = default;
                            opts_idx += 1;
                            continue;
                        }
                    },
                    ValueT => {
                        if (field.defaultValue(ValueT)) |default| {
                            from_vals[vals_idx] = default;
                            vals_idx += 1;
                            continue;
                        }
                    },
                    else => {},
                }
                const field_info = @typeInfo(FieldT);
                // Handle non-Argument Types.
                switch (field_info) {
                    // Commands
                    .@"fn", .@"struct" => {
                        const sub_config = comptime subConfig: {
                            var new_config = from_config;
                            new_config.cmd_name = arg_name;
                            new_config.cmd_description = arg_description orelse "The '" ++ arg_name ++ "' Command.";
                            break :subConfig new_config;
                        };
                        from_cmds[cmds_idx] = from(FieldT, sub_config);
                        cmds_idx += 1;
                    },
                    // Options
                    // TODO - Handle Command Types passed as Optionals?
                    .optional => {
                        from_opts[opts_idx] = (OptionT.from(field, .{ 
                            .name = arg_name,
                            .short_name = if (from_config.attempt_short_opts) optShortName(
                                arg_name,
                                short_names,
                                &short_idx,
                                from_config.excluded_short_opts,
                            ) else null,
                            .long_name = arg_name,
                            .ignore_incompatible = from_config.ignore_incompatible,
                            .opt_description = arg_description orelse "The '" ++ arg_name ++ "' Option.",
                        }) orelse continue);
                        opts_idx += 1;
                    },
                    // Values
                    .bool, .int, .float, .pointer, .@"enum" => {
                        if (from_config.default_val_opts and field.default_value_ptr != null) {
                            from_opts[opts_idx] = (OptionT.from(field, .{
                                .name = arg_name,
                                .short_name = if (from_config.attempt_short_opts) optShortName(
                                    arg_name, 
                                    short_names, 
                                    &short_idx,
                                    from_config.excluded_short_opts,
                                ) else null, 
                                .long_name = arg_name,
                                .ignore_incompatible = from_config.ignore_incompatible,
                                .opt_description = arg_description,
                            }) orelse continue);
                            opts_idx += 1;
                            continue;
                        }
                        from_vals[vals_idx] = (ValueT.from(field, .{
                            .ignore_incompatible = from_config.ignore_incompatible,
                            .val_name = arg_name,
                            .val_description = arg_description orelse "The '" ++ arg_name ++ "' Value.",
                        }) orelse continue);
                        vals_idx += 1;
                    },
                    // Multi
                    .array => |ary| {
                        const ary_info = @typeInfo(ary.child);
                        switch (ary_info) {
                            // Options
                            .optional => {
                                from_opts[opts_idx] = OptionT.from(field, .{
                                    .name = arg_name,
                                    .short_name = if (from_config.attempt_short_opts) optShortName(
                                        arg_name, 
                                        short_names, 
                                        &short_idx,
                                        from_config.excluded_short_opts,
                                    ) else null, 
                                    .long_name = arg_name,
                                    .ignore_incompatible = from_config.ignore_incompatible,
                                    .opt_description = arg_description orelse "The '" ++ arg_name ++ "' Value.",
                                }) orelse continue;
                                opts_idx += 1;
                            },
                            // Values
                            .bool, .int, .float, .pointer, .@"enum" => {
                                from_vals[vals_idx] = ValueT.from(field, .{
                                    .ignore_incompatible = from_config.ignore_incompatible,
                                    .val_name = arg_name,
                                    .val_description = arg_description orelse "The '" ++ arg_name ++ "' Value.",
                                }) orelse continue;
                                vals_idx += 1;
                            },
                            else => if (!from_config.ignore_incompatible) @compileError("The field '" ++ field.name ++ "' of Type 'Array' is incompatible. Arrays must contain one of the following Types: Bool, Int, Float, Pointer (const u8), or their Optional counterparts."),
                        }
                    },
                    // Incompatible
                    else => if (!from_config.ignore_incompatible) @compileError("The field '" ++ field.name ++ "' of Type '" ++ @typeName(FieldT) ++ "' is incompatible as it cannot be converted to a Command, Option, or Value."),
                }
            }
            var cmd_name_buf: [@typeName(FromT).len]u8 = undefined;
            const cmd_name = if (from_config.cmd_name) |c_name| c_name else cmdName: {
                if (!from_config.convert_syntax) break :cmdName @typeName(FromT) else {
                    _ = mem.replace(u8, @typeName(FromT), "_", "-", cmd_name_buf[0..]);
                    const cmd_name_out = cmd_name_buf;
                    break :cmdName cmd_name_out[0..];
                }
            };
            const from_cmds_out = from_cmds_buf;
            const from_opts_out = from_opts_buf;
            const from_vals_out = from_vals_buf;

            return @This(){
                .name = cmd_name,
                .alias_names = from_config.cmd_alias_names,
                .description = from_config.cmd_description,
                .examples = from_config.cmd_examples,
                .hidden = from_config.cmd_hidden,
                .help_prefix = from_config.cmd_help_prefix,
                .cmd_groups = from_config.cmd_groups,
                .cmd_group = from_config.cmd_group,
                .sub_cmds = if (cmds_idx > 0) from_cmds_out[0..cmds_idx] else null,
                .opts = if (opts_idx > 0) from_opts_out[0..opts_idx] else null,
                .vals = if (vals_idx > 0) from_vals_out[0..vals_idx] else null,
                .sub_cmds_mandatory = from_config.sub_cmds_mandatory,
                .vals_mandatory = from_config.vals_mandatory,
                .case_sensitive = from_config.case_sensitive,
            };
        }
        /// Create a deconflicted Option short name from the provided `arg_name` and existing `short_names`.
        fn optShortName(
            arg_name: []const u8,
            short_names: []u8,
            short_idx: *u8,
            excluded_short_opts: []const u8,
        ) ?u8 {
            return shortName: {
                for (arg_name) |char| {
                    const ul_chars: [2]u8 = .{ toLower(char), toUpper(char) };
                    for (ul_chars) |ul| {
                        if (
                            short_idx.* > 0 and (
                                utils.indexOfEql(u8, short_names[0..short_idx.*], ul) != null or
                                utils.indexOfEql(u8, excluded_short_opts[0..], ul) != null
                            )
                        ) continue;
                        short_names[short_idx.*] = ul;
                        short_idx.* += 1;
                        break :shortName ul;
                    }
                }
                break :shortName null;
            };
        }

        /// Create a Command from the provided Function (`from_fn`).
        /// The provided Function must be Comptime-known.
        ///
        /// Types are converted as follows:
        /// - Functions, Structs, Unions = Commands
        /// - Valid Single-Parameters = Single-Values (Valid Values can be found under `Value.zig/Generic`.)
        /// - Valid Array/Slice-Parameters = Multi-Values
        /// - Note: Options can not be generated from Functions due to the lack of parameter names in `std.lang.Type.@"fn"`.
        pub fn fromFn(comptime FromFn: type, comptime from_config: FromConfig) @This() {
            const from_info = @typeInfo(FromFn);
            if (from_info != .@"fn") //
                @compileError("Provided Type is not a Function.");
            var from_cmds_buf: [from_config.max_cmds]@This() = undefined;
            const from_cmds = from_cmds_buf[0..];
            var cmds_idx: u8 = 0;
            var from_vals_buf: [from_config.max_vals]ValueT = undefined;
            const from_vals = from_vals_buf[0..];
            var vals_idx: u8 = 0;
            const arg_details = from_config.sub_descriptions; //StaticStringMap([]const u8).initComptime(from_config.sub_descriptions);
            const params = ValueT.TypeComponent.compList(FromFn);
            const start_idx = //
                if (from_config.ignore_first) 1 //
                else 0;
            inline for (params[start_idx..], 0..) |param, idx| {
                const ParamT = param.T orelse @compileError(fmt.comptimePrint("Missing Parameter Type: {d}", .{ idx }));
                switch (ParamT) {
                    Io, mem.Allocator => continue,
                    else => {},
                }
                const arg_name: ?[]const u8 = if (idx < arg_details.len) arg_details[idx][0] else null;
                const arg_description: ?[]const u8 = if (idx < arg_details.len) arg_details[idx][1] else null;
                //const arg_description = "No description. (Descriptions cannot currently be generated from Function Parameters.)";//arg_descriptions.get(param.name);
                // Handle Argument Types.
                switch (@typeInfo(ParamT)) {
                    // Commands
                    .@"fn", .@"struct", .@"union" => {
                        const sub_config = comptime subConfig: {
                            var new_config = from_config;
                            new_config.cmd_name = arg_name orelse "cmd-" ++ &.{ cmds_idx + 48 };
                            new_config.cmd_description = arg_description orelse "The '" ++ new_config.cmd_name ++ "' Command.";
                            new_config.sub_descriptions = &.{ .{ "__nosubdescriptionsprovided__", "" } };
                            break :subConfig new_config;
                        };
                        from_cmds[cmds_idx] = from(ParamT, sub_config);
                        cmds_idx += 1;
                    },
                    // Values
                    .bool, .int, .float, .optional, .pointer, .@"enum" => {
                        from_vals[vals_idx] = (ValueT.from(param, .{
                            .ignore_incompatible = from_config.ignore_incompatible,
                            .val_name = arg_name orelse "val-" ++ .{ '0', (vals_idx + 48) },
                            .val_description = arg_description orelse "",
                        }) orelse continue);
                        vals_idx += 1;
                    },
                    // Multi
                    .array => |ary| {
                        const ary_info = @typeInfo(ary.child);
                        switch (ary_info) {
                            // Values
                            .bool, .int, .float, .optional, .pointer, .@"enum" => {
                                from_vals[vals_idx] = ValueT.from(param, .{
                                    .ignore_incompatible = from_config.ignore_incompatible,
                                    .val_name = arg_name orelse "val-" ++ .{ '0', (vals_idx + 48) },
                                    .val_description = arg_description orelse ""
                                }) orelse continue;
                                vals_idx += 1;
                            },
                            else => if (!from_config.ignore_incompatible) @compileError("The parameter of Type 'Array' is incompatible. Arrays must contain one of the following Types: Bool, Int, Float, Pointer (const u8), or their Optional counterparts."),
                        }
                    },
                    // Incompatible
                    else => if (!from_config.ignore_incompatible) @compileError("The parameter of Type '" ++ @typeName(ParamT) ++ "' is incompatible as it cannot be converted to a Command or Value."),
                }
            }

            const from_cmds_out = from_cmds_buf;
            const from_vals_out = from_vals_buf;

            return @This(){
                .name = if (from_config.cmd_name) |c_name| c_name else @typeName(FromFn),
                .alias_names = from_config.cmd_alias_names,
                .description = from_config.cmd_description,
                .examples = from_config.cmd_examples,
                .hidden = from_config.cmd_hidden,
                .cmd_groups = from_config.cmd_groups,
                .cmd_group = from_config.cmd_group,
                .help_prefix = from_config.cmd_help_prefix,
                .sub_cmds = if (cmds_idx > 0) from_cmds_out[0..cmds_idx] else null,
                .vals = if (vals_idx > 0) from_vals_out[0..vals_idx] else null,
                .sub_cmds_mandatory = from_config.sub_cmds_mandatory,
                .vals_mandatory = true,
                .case_sensitive = from_config.case_sensitive,
            };
        }

        /// Config for creating Structs from Commands using `to()`.
        pub const ToConfig = struct {
            /// Allow Unset Options and Values to be included.
            /// When this is active, an attempt will be made to use the Struct's default value (if available) in the event of an Unset Option/Value.
            allow_unset: bool = true,
            /// Ignore Incompatible Types. Incompatible Types are those that fall outside of the conversion rules listed under `from()`.
            /// When this is active, an attempt will be made to use the Struct's default value (if available) in the event of an Incompatible Type.
            /// This will also allow Values to be set to sane defaults for Integers and Floats (0) as well as Strings ("").
            allow_incompatible: bool = true,
            /// Convert dashes '-' to underscores '_' in field names.
            /// Be sure to set the counterpart to this flag in the `FromConfig` if this Command will be converted from a Struct or Union.
            convert_syntax: bool = true,
            /// Allow Fields with a default value to come from Options or Values.
            /// There's a corresponding field in the `FromConfig`.
            default_val_opts: bool = true,
        };

        /// Convert this Command to an instance of the provided Struct or Union Type (`toT`).
        /// This is the inverse of `from()`.
        ///
        /// Types are converted as follows:
        /// - Commmands: Structs or Unions by recursively calling `to()`.
        /// - Single-Options: Optional versions of Values.
        /// - Single-Values: Booleans, Integers (Signed/Unsigned), and Pointers (`[]const u8`) only)
        /// - Multi-Options/Values: Arrays of the corresponding Optionals or Values.
        // TODO: Catch more error cases for Incompatible Types (i.e. Pointer not (`[]const u8`).
        pub fn to(self: *const @This(), comptime ToT: type, to_config: ToConfig) !ToT {
            const alloc = self._alloc orelse return error.CommandNotInitialized;
            const type_info = @typeInfo(ToT);
            if (type_info == .@"union") {
                const vals_idx = //
                    if (self.vals) |vals| valsIdx: {
                        var idx: u8 = 0;
                        for (vals) |val| {
                            if (val.isSet()) //
                                idx += 1;
                        }
                        break :valsIdx idx;
                    } //
                    else 0;
                const opts_idx = //
                    if (self.opts) |opts| optsIdx: {
                        var idx: u8 = 0;
                        for (opts) |opt| { 
                            if (
                                opt.val.isSet() and
                                !mem.eql(u8, opt.name, "usage") and
                                !mem.eql(u8, opt.name, "help")
                            ) idx += 1; 
                        }
                        break :optsIdx idx;
                    } //
                    else 0;
                const total_idx = vals_idx + opts_idx;
                if (total_idx > 1) {
                    log.err("Commands from Unions can only hold 1 Value or Option, but '{d}' were given.", .{ total_idx });
                    return error.ExpectedOnlyOneValOrOpt;
                }
            }
            const vals = getVals: {
                var vals_list: ArrayList(ValueT) = .empty;
                errdefer vals_list.deinit(alloc);
                try vals_list.appendSlice(alloc, self.vals orelse &.{});
                if (to_config.default_val_opts) optVals: {
                    for (self.opts orelse break :optVals) |opt| //
                        try vals_list.append(alloc, opt.val);
                }
                break :getVals try vals_list.toOwnedSlice(alloc);
            };
            defer alloc.free(vals);
            var out: ToT = undefined;
            const fields = comptime ValueT.TypeComponent.compList(ToT);
            inline for (fields) |field| {
                const FieldT = field.T.?;
                if (FieldT == @This() or FieldT == OptionT or FieldT == ValueT) //
                    continue;
                var arg_name_buf: [field.name.len]u8 = field.name[0..].*;
                const arg_name = if (!to_config.convert_syntax) field.name else argName: {
                    _ = mem.replace(u8, field.name[1..], "_", "-", arg_name_buf[1..]);
                    break :argName arg_name_buf[0..];
                };
                const field_info = @typeInfo(FieldT);
                switch (field_info) {
                    // Commands
                    .@"struct" => {
                        @field(out, field.name) = //
                            if (self.subCmd() != null and mem.eql(u8, self.subCmd().?.name, arg_name)) //
                                try self.subCmd().?.to(FieldT, to_config) //
                            else if (to_config.allow_unset) FieldT{} //
                            else return error.ValueNotSet;
                    },
                    .@"union" => if (self.subCmd() != null and mem.eql(u8, self.subCmd().?.name, arg_name)) {
                        return @unionInit(ToT, field.name, try self.subCmd().?.to(FieldT, to_config));
                    },
                    // Options
                    .optional => |f_opt| if (self.opts) |opts| {
                        for (opts) |opt| {
                            if (mem.eql(u8, opt.name, arg_name)) {
                                if (!opt.val.isSet() and type_info == .@"struct") {
                                    if (!to_config.allow_unset) return error.ValueNotSet;
                                    @field(out, field.name) = //
                                        if (field.default_value_ptr) |def_val| //
                                            @as(*const FieldT, @ptrCast(@alignCast(def_val))).* //
                                        else null;
                                    break;
                                }
                                if (type_info == .@"union") //
                                    return @unionInit(ToT, field.name, opt.val.getAs(f_opt.child) catch continue); 
                                @field(out, field.name) = try opt.val.getAs(f_opt.child);
                            }
                        }
                    },
                    // Values
                    .bool, .int, .float, .pointer, .@"enum" => {
                        for (vals) |val| {
                            if (mem.eql(u8, val.name(), arg_name)) {
                                //if (!val.isSet() and val.entryIdx() == val.maxEntries() and type_info == .@"struct") {
                                if (!val.isSet() and type_info == .@"struct") {
                                    if (!to_config.allow_unset) //
                                        return error.ValueNotSet;
                                    const def_val = field.default_value_ptr orelse {
                                        log.err("The Field '{s}' has no default value.", .{ field.name });
                                        return error.NoDefaultValue;
                                    };
                                    @field(out, field.name) = @as(*const FieldT, @ptrCast(@alignCast(def_val))).*;
                                    break;
                                }
                                if (type_info == .@"union") return @unionInit(ToT, field.name, val.getAs(FieldT) catch continue); 
                                @field(out, field.name) = val.getAs(FieldT) catch |err| setVal: {
                                    if (!to_config.allow_incompatible) //
                                        return error.IncompatibleType;
                                    break :setVal switch (field_info) {
                                        .bool => false,
                                        .int, .float, => @as(FieldT, 0),
                                        .pointer => "",
                                        else => return err,
                                    };
                                };
                            }
                        } 
                    },
                    // Multi
                    .array => |ary| {
                        const ary_info = @typeInfo(ary.child);
                        switch (ary_info) {
                            // - Options
                            .optional => |a_opt| if (self.opts) |opts| {
                                for (opts) |opt| {
                                    if (mem.eql(u8, opt.name, arg_name)) {
                                        if (!opt.val.isSet() and type_info == .@"struct") {
                                            if (!to_config.allow_unset) return error.ValueNotSet;
                                            @field(out, field.name) = //
                                                if (field.default_value_ptr) |def_val| //
                                                    @as(*const FieldT, @ptrCast(@alignCast(def_val))).* //
                                                else //
                                                    @splat(null);
                                            break;
                                        }
                                        const val_tag = //
                                            if (a_opt.child == []const u8) "string" //
                                            else @typeName(a_opt.child);
                                        var f_ary: FieldT = undefined;
                                        for (f_ary[0..], 0..) |*elm, idx| //
                                            elm.* = @field(opt.val.generic, val_tag).state(false)._set_args[idx];
                                        if (type_info == .@"union") //
                                            return @unionInit(ToT, field.name, f_ary);
                                        @field(out, field.name) = f_ary;
                                        break;
                                    }
                                }
                            },
                            // - Values
                            .bool, .int, .float, .pointer => {
                                for (vals) |val| {
                                    if (mem.eql(u8, val.name(), arg_name)) {
                                        if (!val.isSet() and val.entryIdx() == val.maxEntries() and type_info == .@"struct") {
                                            if (!to_config.allow_unset) //
                                                return error.ValueNotSet;
                                            const def_val = field.default_value_ptr orelse {
                                                log.err("The Field '{s}' has no default value.", .{ field.name });
                                                return error.NoDefaultValue;
                                            };
                                            @field(out, field.name) = @as(*const FieldT, @ptrCast(@alignCast(def_val))).*;
                                            break;
                                        }
                                        const val_tag = //
                                            if (ary.child == []const u8) "string" //
                                            else @typeName(ary.child);
                                        var f_ary: FieldT = undefined;
                                        for (f_ary[0..], 0..) |*elm, idx| elm.* = @field(val.generic, val_tag).state(false)._set_args[idx] orelse elmVal: {
                                            break :elmVal switch (ary_info) {
                                                .bool => false,
                                                .int, .float, => @as(ary.child, 0),
                                                .pointer => "",    
                                                else => if (!to_config.allow_incompatible) return error.IncompatibleType,
                                            };
                                        };
                                        if (type_info == .@"union") //
                                            return @unionInit(ToT, field.name, f_ary); 
                                        @field(out, field.name) = f_ary;
                                        break;
                                    }
                                } 
                            },
                            else => {
                                if (!to_config.allow_incompatible) //
                                    return error.IncompatibleType;
                            },
                        }
                    },
                    else => {
                        if (!to_config.allow_incompatible) //
                            return error.IncompatibleType;
                    },
                }
            }
            return out;
        }

        ///// Call Errors
        //pub const CallError = error {
        //    ExpectedMoreParameters,
        //    FunctionRequiresAllocator,
        //    FunctionRequiresIo,
        //    FunctionRequiresMoreParameters,
        //    RequestedTypeMismatch,
        //    ValueNotSet,
        //};
        /// Call Context
        pub const CallContext = struct {
            fn_self: ?*anyopaque = null,
            io: ?Io = null,
            alloc: ?mem.Allocator = null,
        };
        /// Call this Command as the provided Function (`call_fn`), returning the provided Return Type (`ReturnT`).
        /// If the Return Type is an Error Union, this method expects only the payload Type.
        /// If the Function has a `self` parameter it can be provided using (`fn_self`), otherwise this can be `null`.
        /// This effectively wraps the `@call()` builtin function by using this Command's Values as the function parameters.
        pub fn callAs(
            self: *const @This(),
            comptime call_fn: anytype,
            ctx: CallContext,
            comptime ReturnT: type,
        ) !ReturnT {
            const fn_info = @typeInfo(@TypeOf(call_fn));
            const fn_name = @typeName(@TypeOf(call_fn));
            comptime {
                if (fn_info != .@"fn") //
                    @compileError(fmt.comptimePrint("Expected a Function but received '{s}'.", .{ fn_name }));
                if (fn_info.@"fn".return_type.? != ReturnT) checkErrorUnion: {
                    const return_info = @typeInfo(fn_info.@"fn".return_type.?);
                    if (return_info == .error_union and return_info.error_union.payload == ReturnT) //
                        break :checkErrorUnion;
                    @compileError(fmt.comptimePrint("The Return Type of '{s}' does not match the provided Return Type '{s}'.", .{ fn_name, @typeName(ReturnT) }));
                }
            }
            const cmd_vals = self.vals orelse {
                log.err("The provided function requires {d} parameters but only {d} was/were provided.", .{
                    fn_info.@"fn".param_types.len,
                    if (self.vals == null) 0 //
                    else self.vals.?.len,
                });
                return error.ExpectedMoreParameters;
            };
            const params = valsToParams: {
                const param_types = comptime paramTypes: {
                    var types: [fn_info.@"fn".param_types.len]type = undefined;
                    for (types[0..], fn_info.@"fn".param_types) |*T, ParamT| //
                        T.* = ParamT orelse @compileError("Anytype Parameters are not supported.");
                    break :paramTypes types;
                };
                var params_tuple: @Tuple(param_types[0..]) = undefined;
                var val_idx: usize = 0;
                inline for (param_types, &params_tuple, 0..) |ParamT, *param, idx| {
                    param.* = setParam: {
                        if (idx == 0) if (ctx.fn_self) |fn_self| {
                            break :setParam switch (@typeInfo(ParamT)) {
                                .pointer => @alignCast(@ptrCast(fn_self)),
                                else => @as(*ParamT, @alignCast(@ptrCast(fn_self))).*,
                            };
                        };
                        if (ParamT == Io) {
                            const io = ctx.io orelse {
                                log.err("The Function `{s}` requires an `Io` Parameter, but one was not provided", .{ fn_name });
                                return error.FunctionRequiresIo;
                            };
                            val_idx -|= 1;
                            break :setParam io;
                        }
                        if (ParamT == mem.Allocator) {
                            const alloc = ctx.alloc orelse {
                                log.err("The Function `{s}` requires an `Allocator` Parameter, but one was not provided", .{ fn_name });
                                return error.FunctionRequiresAllocator;
                            };
                            val_idx -|= 1;
                            break :setParam alloc;
                        }
                        if (val_idx >= cmd_vals.len) {
                            log.err("The Function `{s}` requires more Parameters than the Command `{s}` provides.", .{ fn_name, self.name });
                            return error.FunctionRequiresMoreParameters;
                        }
                        break :setParam try cmd_vals[val_idx].getAs(@TypeOf(param.*));
                    };
                }
                break :valsToParams params_tuple;
            };
            return @call(.auto, call_fn, params);
        }

        ///// Create Sub Commands Enum.
        ///// This is useful for switching on the Sub Commands of this Command during analysis, but the Command (`self`) must be comptime-known.
        ///// Prefer to use `checkSubCmd`() and `matchSubCmd`() with conditional `if` statements.
        //pub fn SubCommandsEnum(comptime self: *const @This()) ?type {
        //    if (self.sub_cmds == null) return null; //@compileError("Could not create Sub Commands Enum. This Command has no Sub Commands.");
        //    var cmd_fields: [self.sub_cmds.?.len]builtin.Type.EnumField = undefined;
        //    for (self.sub_cmds.?, cmd_fields[0..], 0..) |cmd, *field, idx| {
        //        field.* = .{
        //            .name = cmd.name,
        //            .value = idx,
        //        };
        //    }
        //    return @Type(builtin.Type{
        //        .@"enum" = .{
        //            .tag_type = u8,
        //            .fields = cmd_fields[0..],
        //            .decls = &.{},
        //            .is_exhaustive = true,
        //        }
        //    });
        //}

        /// Config for the Validation of this Command.
        pub const ValidateConfig = struct {
            // Check Argument Groups to ensure they exist.
            check_arg_groups: bool = true,
            // Check Command Alias Names to ensure they're distinct.
            check_cmd_aliases: bool = true,
            // Check Option Alias Names to ensure they're distinct.
            check_opt_aliases: bool = true,
            // Check for Usage/Help Commands
            check_help_cmds: bool = true,
            // Check for Usage/Help Options
            check_help_opts: bool = true,
        };

        /// Validate this Command during Comptime using the provided ValidateConfig (`valid_config`).
        /// This will check for:
        /// - Distinct Sub Commands, Options, and Values
        /// - Existing Argument Groups
        /// - Distinct Command & Option Alias Names.
        pub fn validate(comptime self: *const @This(), comptime valid_config: ValidateConfig) void {
            comptime ensureComptime(@TypeOf(self));
            comptime {
                @setEvalBranchQuota(100_000);
                const usage_help_strs: [max_args][]const u8 = uhStrs: {
                    const arg_strs: [max_args - 2][]const u8 = @splat("");
                    break :uhStrs .{ "usage", "help" } ++ arg_strs;
                };
                // Check for distinct Sub Commands and Validate them.
                if (self.sub_cmds) |cmds| {
                    const idx_offset: u2 = //
                        if (valid_config.check_help_cmds) 2 //
                        else 0;
                    var distinct_cmd: [max_args][]const u8 = //
                        if (!valid_config.check_help_cmds) @splat("") //
                        else usage_help_strs;
                    for (cmds, 0..) |cmd, idx| {
                        if (self.case_sensitive and utils.indexOfEql([]const u8, distinct_cmd[0..idx], cmd.name) != null) //
                            @compileError("The Sub Command '" ++ cmd.name ++ "' is set more than once.");
                        if (!self.case_sensitive and utils.indexOfEqlIgnoreCase(distinct_cmd[0..idx], cmd.name) != null) //
                            @compileError("The Sub Command '" ++ cmd.name ++ "' is set more than once.");
                        distinct_cmd[idx + idx_offset] = cmd.name;
                    }
                }
                // Check for distinct Options.
                if (self.opts) |opts| {
                    const idx_offset: u2 = //
                        if (valid_config.check_help_cmds) 2 //
                        else 0;
                    var distinct_name: [max_args][]const u8 = //
                        if (!valid_config.check_help_opts) @splat("") //
                        else usage_help_strs;
                    var distinct_short: [max_args]u8 = //
                        if (!valid_config.check_help_opts) @splat('\x00') //
                        else .{ 'u', 'h' } ++ @as([max_args - 2]u8, @splat('\x00'));
                    var distinct_long: [max_args][]const u8 = //
                        if (!valid_config.check_help_opts) @splat("") //
                        else usage_help_strs;
                    for (opts, 0..) |opt, idx| {
                        if (utils.indexOfEql([]const u8, distinct_name[0..], opt.name) != null) //
                            @compileError("The Option '" ++ opt.name ++ "' is set more than once.");
                        distinct_name[idx + idx_offset] = opt.name;
                        if (opt.short_name != null and utils.indexOfEql(u8, distinct_short[0..], opt.short_name.?) != null) //
                            @compileError("The Option Short Name '" ++ .{ opt.short_name.? } ++ "' is set more than once.");
                        distinct_short[idx + idx_offset] = opt.short_name orelse ' ';
                        if (opt.long_name) |long_name| {
                            if ( //
                                (opt.case_sensitive and utils.indexOfEql([]const u8, distinct_long[0..], long_name) != null) or //
                                (!opt.case_sensitive and utils.indexOfEqlIgnoreCase(distinct_long[0..], long_name) != null) //
                            ) @compileError("The Option Long Name '" ++ long_name ++ "' is set more than once.");
                        }
                        distinct_long[idx + idx_offset] = opt.long_name orelse "a!garbage@long#name$";
                    }
                }
                // Check for distinct Values.
                if (self.vals) |vals| {
                    var distinct_val: [max_args][]const u8 = @splat("");
                    for (vals, 0..) |val, idx| {
                        if (utils.indexOfEql([]const u8, distinct_val[0..], val.name()) != null) //
                            @compileError("The Value '" ++ val.name ++ "' is set more than once.");
                        distinct_val[idx] = val.name();
                    }
                }
                // Check for existing Argument Groups.
                if (valid_config.check_arg_groups) {
                    // - Command Groups.
                    if (self.sub_cmds) |cmds| cmdGroups: {
                        const groups = self.cmd_groups orelse break :cmdGroups;
                        checkCmds: for (cmds) |cmd| {
                            if (utils.indexOfEql([]const u8, groups, cmd.cmd_group orelse continue :checkCmds) == null) //
                                @compileError("The Command '" ++ cmd.name ++ "' has non-existent Group '" ++ cmd.cmd_group.? ++ "'.\n" ++ 
                                    "This validation check can be disabled using `Command.Custom.ValidateConfig.check_arg_groups`.");
                        }
                    }
                    // - Option Groups.
                    if (self.opts) |opts| optGroups: {
                        const groups = self.opt_groups orelse break :optGroups;
                        checkCmds: for (opts) |opt| {
                            if (utils.indexOfEql([]const u8, groups, opt.opt_group orelse continue :checkCmds) == null) //
                                @compileError("The Option '" ++ opt.name ++ "' has non-existent Group '" ++ opt.opt_group.? ++ "'.\n" ++
                                    "This validation check can be disabled using `Command.Custom.ValidateConfig.check_arg_groups`.");
                        }
                    }
                    // - Mandatory Option Groups.
                    if (self.mandatory_opt_groups) |man_groups| {
                        if (self.opt_groups) |groups| {
                            for (man_groups) |man_group| {
                                if (utils.indexOfEql([]const u8, groups, man_group) == null)
                                    @compileError(fmt.comptimePrint("The Mandatory Option Group {s} is not in the given Option Groups.", .{ man_group }));
                            }
                        }
                        else @compileError("Mandatory Option Groups must be a subset of Option Groups but no Option Groups were given.");
                    }
                    // - Value Groups.
                    if (self.vals) |vals| valGroups: {
                        const groups = self.val_groups orelse break :valGroups;
                        checkCmds: for (vals) |val| {
                            if (utils.indexOfEql([]const u8, groups, val.valGroup() orelse continue :checkCmds) == null) //
                                @compileError("The Value '" ++ val.name() ++ "' has non-existent Group '" ++ val.valGroup.? ++ "'.\n" ++
                                    "This validation check can be disabled using `Command.Custom.ValidateConfig.check_arg_groups`.");
                        }
                    }
                }
                // Check for Distinct Command Alias Names.
                if (valid_config.check_cmd_aliases) distinctAliases: {
                    const cmds = self.sub_cmds orelse break :distinctAliases;
                    checkCmds1: for (cmds) |cmd_1| {
                        checkCmds2: for (cmds) |cmd_2| {
                            if (mem.eql(u8, cmd_1.name, cmd_2.name)) //
                                continue :checkCmds2;
                            checkAliases: for (cmd_1.alias_names orelse continue :checkCmds1) |alias| {
                                const case_sense = cmd_1.case_sensitive or cmd_2.case_sensitive;
                                if ( //
                                    (case_sense and mem.eql(u8, cmd_2.name, alias)) or //
                                    (!case_sense and ascii.eqlIgnoreCase(cmd_2.name, alias)) //
                                )
                                    @compileError(
                                        "The Command '" ++ cmd_1.name ++ "' has Alias '" ++ alias ++ "' which overshadows the Command '" ++ 
                                        cmd_2.name ++ "'.\n" ++ 
                                        "This validation check can be disabled using `Command.Custom.ValidateConfig.check_cmd_aliases`."
                                    );
                                if ( //
                                    (case_sense and utils.indexOfEql([]const u8, cmd_2.alias_names orelse continue :checkAliases, alias) != null) or //
                                    (!case_sense and utils.indexOfEqlIgnoreCase(cmd_2.alias_names orelse continue :checkAliases, alias) != null) //
                                )
                                    @compileError(
                                        "The Command '" ++ cmd_1.name ++ "' has Alias '" ++ alias ++ "' which overshadows an Alias of the Command '" ++ 
                                        cmd_2.name ++ "'.\n" ++
                                        "This validation check can be disabled using `Command.Custom.ValidateConfig.check_cmd_aliases`."
                                    );
                            }
                        }
                    }
                }
                // Check for Distinct Option Alias Long Names.
                if (valid_config.check_opt_aliases) distinctAliases: {
                    const opts = self.opts orelse break :distinctAliases;
                    checkCmds1: for (opts) |opt_1| {
                        const opt_1_ln = opt_1.long_name orelse {
                            if (opt_1.alias_long_names) |_| //
                                @compileError(fmt.comptimePrint("The Option {s} has aliases but no long name.", .{ opt_1.name }));
                            continue :checkCmds1;
                        };
                        checkCmds2: for (opts) |opt_2| {
                            const opt_2_ln = opt_2.long_name orelse {
                                if (opt_2.alias_long_names) |_| //
                                    @compileError(fmt.comptimePrint("The Option {s} has aliases but no long name.", .{ opt_2.name }));
                                continue :checkCmds2;
                            };
                            if (mem.eql(u8, opt_1_ln, opt_2_ln)) //
                                continue :checkCmds2;
                            checkAliases: for (opt_1.alias_long_names orelse continue :checkCmds1) |alias| {
                                const case_sense = opt_1.case_sensitive or opt_2.case_sensitive; 
                                if ( //
                                    (case_sense and mem.eql(u8, opt_2_ln, alias)) or //
                                    (!case_sense and ascii.eqlIgnoreCase(opt_2_ln, alias)) //
                                ) {
                                    @compileError(
                                        "The Option '" ++ opt_1.name ++ "' has Alias '" ++ alias ++ "' which overshadows the Option '" ++ 
                                        opt_2_ln ++ "'.\n" ++ 
                                        "This validation check can be disabled using `Command.Custom.ValidateConfig.check_opt_aliases`."
                                    );
                                }
                                if ( //
                                    (case_sense and utils.indexOfEql([]const u8, opt_2.alias_long_names orelse continue :checkAliases, alias) != null) or //
                                    (!case_sense and utils.indexOfEqlIgnoreCase(opt_2.alias_long_names orelse continue :checkAliases, alias) != null) //
                                ) {
                                    @compileError(
                                        "The Option '" ++ opt_1.name ++ "' has Alias '" ++ alias ++ "' which overshadows an Alias of the Option '" ++ 
                                        opt_2.name ++ "'.\n" ++ 
                                        "This validation check can be disabled using `Command.Custom.ValidateConfig.check_opt_aliases`."
                                    );
                                }
                            }
                        }
                    }
                }
            }
        }

        /// Config for auto-generating Usage/Help Commands & Options during Initialization.
        pub const UsageHelpConfig = struct{
            /// Add Usage/Help message Commands to this Command.
            add_help_cmds: bool = true,
            /// Add Usage/Help message Options to this Command.
            add_help_opts: bool = true,
            /// Set a name for the Usage Options inner Value.
            /// This only takes effect if `add_help_opts` is `true`.
            usage_val_name: []const u8 = "usage_flag",
            /// Set a name for the Help Options inner Value.
            /// This only takes effect if `add_help_opts` is `true`.
            help_val_name: []const u8 = "help_flag",
            /// Set a description format for the Usage Command & Option.
            /// Must support the following format types in this order:
            /// 1. String (Command Name)
            usage_desc_fmt: []const u8 = "Show the '{s}' usage display.",
            /// Set a description format for the Help Command & Option.
            /// Must support the following format types in this order:
            /// 1. String (Command Name)
            help_desc_fmt: []const u8 = "Show the '{s}' help display.",
            /// Add Help Argument Group for Usage/Help Commands.
            /// Note, this will only take effect if `add_help_cmds` is `true`.
            add_cmd_help_group: AddHelpGroup = .add_if_others,
            /// Add Help Argument Group for Usage/Help Options.
            /// Note, this will only take effect if `add_help_opts` is `true`.
            add_opt_help_group: AddHelpGroup = .add_if_others,
            /// Help Argument Group Name.
            help_group_name: []const u8 = "HELP",

            /// Determine behavior for adding a Help Argument Group.
            pub const AddHelpGroup = enum {
                /// Add if there are other Argument Groups.
                add_if_others,
                /// Add regardless of other Argument Groups.
                add,
                /// Do not add.
                do_not_add,
            };
        };

        /// Config for the Initialization of this Command.
        pub const InitConfig = struct {
            /// Validate this Command.
            validate_cmd: bool = true,
            /// Validation Config
            valid_config: ValidateConfig = .{},
            /// Usage/Help Config
            help_config: UsageHelpConfig = .{},
            /// Initialize this Command's Sub Commands.
            init_subcmds: bool = true,
        };

        /// Initialize this Command with the provided InitConfig (`init_config`) by duplicating it with the provided Allocator (`alloc`) for Runtime use.
        /// This should be used after this Command has been created in Comptime.
        pub fn init(comptime self: *const @This(), alloc: mem.Allocator, comptime init_config: InitConfig) !*@This() {
            comptime ensureComptime(@TypeOf(self));
            return self.initCtx(init_config, true, null, alloc);
        }

        /// Initialize Recursively with Context (`is_root_cmd`).
        /// *INTERNAL USE*
        fn initCtx(
            comptime self: *const @This(),
            comptime init_config: InitConfig,
            comptime is_root_cmd: bool,
            parent_cmd: ?*const @This(),
            init_alloc: mem.Allocator,
        ) !if (is_root_cmd) *@This() else @This() {
            const help_config = init_config.help_config;
            // Validate this Command
            if (init_config.validate_cmd) {
                comptime var valid_config = init_config.valid_config;
                valid_config.check_help_cmds = help_config.add_help_cmds;
                valid_config.check_help_opts = help_config.add_help_opts;
                const val_conf = valid_config;
                self.validate(val_conf);
            }
            // Copy this Command
            var init_cmd,
            const alloc = setup: {
                var cmd = try init_alloc.create(@This());
                cmd.* = self.*;
                if (is_root_cmd) {
                    cmd._root_alloc = init_alloc;
                    cmd._arena = heap.ArenaAllocator.init(init_alloc);
                    cmd._alloc = cmd._arena.?.allocator();
                } //
                else //
                    cmd._alloc = init_alloc;
                break :setup .{ cmd, cmd._alloc.? };
            };
            init_cmd.parent_cmd = parent_cmd;
            init_cmd._state = cmdState: {
                const cmd_state: *State = try alloc.create(State);
                cmd_state.* = .{};
                break :cmdState cmd_state;
            };
            const usage_description = fmt.comptimePrint(help_config.usage_desc_fmt, .{ self.name });
            const help_description = fmt.comptimePrint(help_config.help_desc_fmt, .{ self.name });

            if (help_config.add_help_cmds and (utils.indexOfEql([]const u8, &.{ "help", "usage" }, self.name) == null)) {
                const add_cmd_help_group = switch (help_config.add_cmd_help_group) {
                    .add_if_others => ifOthers: {
                        if (init_cmd.cmd_groups) |cmd_groups| {
                            init_cmd.cmd_groups = try mem.concat(alloc, []const u8, &.{ cmd_groups, &.{ help_config.help_group_name } });
                            break :ifOthers true;
                        }
                        break :ifOthers false;
                    },
                    .add => add: {
                        init_cmd.cmd_groups = //
                            if (init_cmd.cmd_groups) |cmd_groups| try mem.concat(alloc, []const u8, &.{ cmd_groups, &.{ help_config.help_group_name } }) //
                            else try alloc.dupe([]const u8, &.{ help_config.help_group_name });
                        break :add true;
                    },
                    .do_not_add => false,
                };

                const help_sub_cmds = [2]@This(){
                    .{
                        .name = "usage",
                        .cmd_group = if (add_cmd_help_group) help_config.help_group_name else null,
                        .help_prefix = init_cmd.name,
                        .description = usage_description,
                        .parent_cmd = init_cmd,
                        .sub_cmds_mandatory = false,
                        ._alloc = alloc,
                    },
                    .{
                        .name = "help",
                        .cmd_group = if (add_cmd_help_group) help_config.help_group_name else null,
                        .help_prefix = init_cmd.name,
                        .description = help_description,
                        .parent_cmd = init_cmd,
                        .sub_cmds_mandatory = false,
                        ._alloc = alloc,
                    },
                };

                init_cmd.sub_cmds = //
                    if (init_cmd.sub_cmds != null) try mem.concat(alloc, @This(), &.{ init_cmd.sub_cmds.?, help_sub_cmds[0..] }) //
                    else try alloc.dupe(@This(), help_sub_cmds[0..]);
            }

            if (init_config.init_subcmds) addSubCmds: {
                const sub_cmds = //
                    if (self.sub_cmds) |s_cmds| s_cmds //
                    else break :addSubCmds;
                const sub_len = init_cmd.sub_cmds.?.len;
                var init_subcmds = try alloc.alloc(@This(), sub_len);
                inline for (sub_cmds, 0..) |cmd, idx| //
                    init_subcmds[idx] = try cmd.initCtx(init_config, false, init_cmd, alloc);
                if (help_config.add_help_cmds and (utils.indexOfEql([]const u8, &.{ "help", "usage" }, self.name) == null)) {
                    init_subcmds[sub_len - 2] = init_cmd.sub_cmds.?[sub_len - 2];
                    init_subcmds[sub_len - 1] = init_cmd.sub_cmds.?[sub_len - 1];
                }
                init_cmd.sub_cmds = init_subcmds;
            }

            if (self.opts) |opts| {
                var init_opts = try alloc.alloc(@This().OptionT, opts.len);
                inline for (opts, init_opts[0..]) |opt, *i_opt| {
                    i_opt.* = try opt.init(alloc);
                    i_opt.*.parent_cmd = init_cmd;
                    i_opt.*.val.parent_cmd = init_cmd;
                }
                init_cmd.opts = init_opts;
            }

            if (help_config.add_help_opts) {
                const add_opt_help_group = switch (help_config.add_opt_help_group) {
                    .add_if_others => ifOthers: {
                        if (init_cmd.opt_groups) |opt_groups| {
                            init_cmd.opt_groups = try mem.concat(alloc, []const u8, &.{ opt_groups, &.{ help_config.help_group_name } });
                            break :ifOthers true;
                        }
                        break :ifOthers false;
                    },
                    .add => add: {
                        init_cmd.opt_groups = //
                            if (init_cmd.opt_groups) |opt_groups| //
                                try mem.concat(alloc, []const u8, &.{ opt_groups, &.{ help_config.help_group_name } }) //
                            else //
                                try alloc.dupe([]const u8, &.{ help_config.help_group_name });
                        break :add true;
                    },
                    .do_not_add => false,
                };
                var help_opts = [2]OptionT{
                    .{
                        ._alloc = alloc,
                        .opt_group = if (add_opt_help_group) help_config.help_group_name else null,
                        .name = "usage",
                        .short_name = 'u',
                        .long_name = "usage",
                        .description = usage_description,
                        .parent_cmd = init_cmd,
                        .val = ValueT.ofType(bool, .{ .name = "usage_flag" }),
                    },
                    .{
                        ._alloc = alloc,
                        .opt_group = if (add_opt_help_group) help_config.help_group_name else null,
                        .name = "help",
                        .short_name = 'h',
                        .long_name = "help",
                        .description = help_description,
                        .parent_cmd = init_cmd,
                        .val = ValueT.ofType(bool, .{ .name = "help_flag" }),
                    },
                };
                for (help_opts[0..]) |*opt| //
                    opt.* = try opt.init(alloc);
                init_cmd.opts = //
                    if (init_cmd.opts) |init_opts| try mem.concat(alloc, @This().OptionT, &.{ init_opts, help_opts[0..] }) //
                    else try alloc.dupe(OptionT, help_opts[0..]);
            }
            if (self.vals) |vals| {
                var init_vals = try alloc.alloc(@This().ValueT, vals.len);
                inline for (vals, init_vals[0..]) |val, *i_val| {
                    i_val.* = try val.init(alloc);
                    i_val.*.parent_cmd = init_cmd;
                }
                init_cmd.vals = init_vals;
            }
            return //
                if (is_root_cmd) init_cmd //
                else init_cmd.*;
        }

        /// De-initialize the Root Command with its Arena Allocator.
        /// If this Command has not yet been initialized or is not the Root Command, this does nothing.
        pub fn deinit(self: *const @This()) void {
            if (self._arena) |arena| //
                arena.deinit();
            if (self._root_alloc) |root_alloc| //
                root_alloc.destroy(self);
        }

        /// Ensure that the provided Command Type `CommandT` is Comptime Generated.
        /// This provides a more useful error than the Zig compiler in v0.16.
        fn ensureComptime(CommandT: type) void {
            comptime if(CommandT != *const @This()) //
                @compileError("The provided Command Type must be comptime known, but the provided Type is not. Declare it at Container scope or qualify its initializer with `comptime` (ex: `const setup_cmd: CommandT = comptime .{{ ... }};`).");
        }
    };
}

