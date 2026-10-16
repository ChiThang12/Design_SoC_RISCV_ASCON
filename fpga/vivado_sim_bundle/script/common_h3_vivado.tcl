# Common helpers for H3 Vivado scripts.

set ::h3_script_dir [file normalize [file dirname [info script]]]
set ::h3_bundle_dir [file normalize [file join $::h3_script_dir ..]]

proc h3_bundle_dir {} {
    return $::h3_bundle_dir
}

proc h3_src_dir {} {
    return [file join [h3_bundle_dir] src]
}

proc h3_sim_tb_dir {} {
    return [file join [h3_bundle_dir] sim tb]
}

proc h3_work_dir {} {
    return [file join [h3_bundle_dir] vivado_work]
}

proc h3_reports_dir {} {
    set dir [file join [h3_bundle_dir] reports]
    file mkdir $dir
    return $dir
}

proc h3_constraints_dir {} {
    return [file join [h3_bundle_dir] constraints]
}

proc h3_read_design_filelist {} {
    set bundle_dir [h3_bundle_dir]
    set filelist [file join $bundle_dir h3_vivado_filelist.f]
    set fh [open $filelist r]
    set files {}

    while {[gets $fh line] >= 0} {
        set line [string trim $line]
        if {$line eq ""} {
            continue
        }
        if {[string match "#*" $line]} {
            continue
        }
        lappend files [file normalize [file join $bundle_dir $line]]
    }

    close $fh
    return $files
}

proc h3_get_env_or_default {name default_value} {
    if {[info exists ::env($name)] && $::env($name) ne ""} {
        return $::env($name)
    }
    return $default_value
}

proc h3_part {} {
    return [h3_get_env_or_default H3_PART xc7z020clg400-1]
}

proc h3_top {} {
    return [h3_get_env_or_default H3_TOP pynq_z2_h3_top]
}

proc h3_xdc {} {
    return [h3_get_env_or_default H3_XDC [file join [h3_constraints_dir] pynq_z2_h3_100mhz.xdc]]
}
