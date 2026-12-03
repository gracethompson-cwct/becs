# add_customer_node.tcl
#
# Example BECS "Add" wizard (script type: editor).
# Right-click a node or library -> Add -> Examples -> Customer node
#
# Page 1: collect input (with validation)
# Page 2: confirm summary (Prev goes back, Finish applies)
#
# All changes are made AFTER the final Finish, so Cancel at any point leaves
# nothing half-created. Created objects land in the user's uncommitted list;
# the user then runs Verify and Commit as usual. (Wizards cannot call
# becs::jobCommit - the job belongs to the GUI session.)

proc ident { what } {
    if { $what == "type" }    { return "editor" }
    if { $what == "class" }   { return "node,library" }
    # A backslash in the caption creates a submenu: Add -> Examples -> Customer node
    if { $what == "caption" } { return {Examples\Customer node} }
    if { $what == "version" } { return "1.0.0" }
    return ""
}

# Returns an error string, or "" if the input is valid.
proc validate_input { parent name } {
    if { $name == "" } {
        return "Node name is required."
    }
    # Reject a name that already exists directly under the parent.
    foreach oid [becs::objectTreeFind -oid $parent -walkdown 1 -classmask node] {
        if { [becs::objectGetField -oid $oid -fieldname name] == $name } {
            return "A node named '$name' already exists here."
        }
    }
    return ""
}

proc main {} {
    # Object the user right-clicked on
    set parent     $becs::parentoid
    set parentname [becs::objectGetField -oid $parent -fieldname name]

    # Defaults. Using -inout below means the fields keep their values
    # when the user presses Prev and comes back to page 1.
    set name     ""
    set desc     ""
    set addparam 1
    set vlan     100
    set errmsg   ""

    set page 1
    while { 1 } {
        if { $page == 1 } {
            becs::wizFrame -title "Add customer node" \
                -info "<b>Step 1 of 2</b><br>Creates a node under <i>$parentname</i>,\
                       optionally with a parameter object holding the customer VLAN."

            if { $errmsg != "" } {
                becs::wizHtml -label "<font color=red><b>$errmsg</b></font>"
            }

            becs::wizBar    -label "Customer"
            becs::wizString -label "Node name" -inout name \
                -min 1 -max 64 -mask {[A-Za-z0-9_.-]*} \
                -help "Letters, digits, dot, dash and underscore"
            becs::wizString -label "Description" -inout desc -optional

            becs::wizBar      -label "Parameters"
            becs::wizCheckbox -label "Create VLAN parameter object" -inout addparam
            becs::wizInteger  -label "Customer VLAN" -inout vlan -min 1 -max 4094

            becs::wizWait -next

            # An -optional field can come back unset if left empty.
            if { ![info exists desc] } { set desc "" }

            set errmsg [validate_input $parent $name]
            if { $errmsg == "" } { set page 2 }
            # else: loop and redraw page 1 with the error shown

        } else {
            set summary "<b>Parent:</b> $parentname<br>\
                         <b>Node name:</b> $name<br>\
                         <b>Description:</b> $desc<br>"
            if { $addparam } {
                append summary "<b>Parameter:</b> customer_vlan = $vlan"
            } else {
                append summary "<b>Parameter:</b> (none)"
            }

            becs::wizFrame -title "Add customer node" \
                -info "<b>Step 2 of 2</b><br>Check the values and press Finish."
            becs::wizHtml -label $summary

            set btn [becs::wizWait -prev -finish]
            # Exact return strings aren't spelled out in the docs, so match loosely.
            if { [string match -nocase "*prev*" $btn] } {
                set page 1
            } else {
                break
            }
        }
    }

    # ---- Only now touch the configuration tree ----
    if { [catch {
        set opaque {}
        if { $desc != "" } {
            # Custom opaque key; pick your own naming convention.
            set opaque [list custom.description $desc]
        }
        set nodeoid [becs::objectCreate -class node -parentoid $parent \
                         -name $name -opaque $opaque]

        if { $addparam } {
            becs::objectCreate -class parameter -parentoid $nodeoid \
                -name "Customer VLAN" -parameters [list customer_vlan $vlan]
        }
    } err] } {
        becs::log -level 3 -message "add_customer_node.tcl: failed under $parent: $err"
        becs::wizFrame -title "Add customer node"
        becs::wizHtml -label "<font color=red><b>Failed:</b> $err</font>"
        becs::wizWait -finish -nocancel
        return
    }

    becs::log -level 6 -message "add_customer_node.tcl: created node '$name' ($nodeoid) under $parent by $becs::username"
}
