##
## Copy the log of every failed task to a persistent directory.
##
## Why: ${WORKDIR} is removed by rm_work and by rebuilds, so the log
## of a failure is often gone when CI or a developer looks for it.
## Exporting it at event time keeps the evidence.
##
## Usage (local.conf or distro config):
##
##   INHERIT += "export-failed-log"
##   FAILED_LOG_DIR = "${TOPDIR}/failed-logs"
##
## Variables:
##
##   FAILED_LOG_DIR  Destination directory. Created on demand.
##                   Default: ${TOPDIR}/failed-logs
##
## Output: <FAILED_LOG_DIR>/<PF>.<task>.log
##
## Limitations:
##
##   - Handles bb.build.TaskFailed only.  Setscene failures
##     (TaskFailedSilent), parse errors and NoProvider are not
##     covered.
##   - Errors in the handler are reported by BitBake but do not
##     change the build result.
##

FAILED_LOG_DIR ??= "${TMPDIR}/failed-logs"

addhandler export_failed_log
export_failed_log[eventmask] = "bb.build.TaskFailed"

python export_failed_log() {
    import os
    import shutil

    logfile = e.logfile
    # TODO: handle missing logfile (e.g. failure before log creation)
    if not logfile or not os.path.exists(logfile):
        return

    dest = d.getVar('FAILED_LOG_DIR')
    name = '%s.%s.log' % (e._package, e.taskname)

    # TODO: handle OSError (permissions, disk full) and log via bb.warn()
    os.makedirs(dest, exist_ok=True)
    shutil.copy(logfile, os.path.join(dest, name))
}
