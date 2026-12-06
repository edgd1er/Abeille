<?php

    /* This file is part of Plugin abeille for jeedom.
    *
    * Plugin abeille for jeedom is free software: you can redistribute it and/or modify
    * it under the terms of the GNU General Public License as published by
    * the Free Software Foundation, either version 3 of the License, or
    * (at your option) any later version.
    *
    * Plugin abeille for jeedom is distributed in the hope that it will be useful,
    * but WITHOUT ANY WARRANTY; without even the implied warranty of
    * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
    * GNU General Public License for more details.
    *
    * You should have received a copy of the GNU General Public License
    * along with Plugin abeille for jeedom. If not, see <http://www.gnu.org/licenses/>.
    */

    /*
     * Targets for AJAX's requests for developer features
     * This file is executed from Abeille/tmp directory
     */

    /* Developers debug features */
    require_once __DIR__.'/../core/config/Abeille.config.php';
    if (file_exists(dbgFile)) {
        $dbgConfig = json_decode(file_get_contents(dbgFile), TRUE);
        $dbgDeveloperMode = TRUE;

        /* Dev mode: enabling PHP errors logging */
        error_reporting(E_ALL);
        ini_set('error_log', __DIR__.'/../../../log/AbeillePHP.log');
        ini_set('log_errors', 'On');
    }

    try {
        // Reminder: this file is executed from 'Abeille/tmp'
        require_once __DIR__.'/../../../core/php/core.inc.php';
        require_once __DIR__.'/../core/class/AbeilleTools.class.php'; // deamonlogFilter(), pauseDaemons()
        require_once __DIR__.'/../core/php/AbeilleLog.php'; // logMessage(), logDebug()
        include_once __DIR__.'/../core/php/AbeilleGit.php'; // gitFetchAll()

        include_file('core', 'authentification', 'php');
        if (!isConnect('admin')) {
            throw new Exception(__('401 - Accès non autorisé', __FILE__));
        }

        ajax::init();

        logDebug('AbeilleDbgTmp.ajax.php: action='.init('action'));

        /* Devloper mode: Switch/update GIT branch
           WARNING: This is executed from 'Abeille/tmp' not from 'Abeille/core/ajax' */
        if (init('action') == 'switchBranch') {
            $branch = init('branch');
            // $updateOnly = init('updateOnly'); // TODO: No longer required

            logSetConf('AbeilleConfig.log', true);

            $status = 0;
            $error = "";

            $prefix = logGetPrefix(""); // Get log prefix

            /* Creating temp dir */
            // $tmpDir = jeedom::getTmpFolder("Abeille");
            // $doneFile = $tmpDir.'/switchBranch.done';
            // if (file_exists($tmpDir) == false)
            //     mkdir($tmpDir);
            // else if (file_exists($doneFile))
            //     unlink($doneFile); // Removing 'switchBranch.done' file

            /* Creating a copy of 'switchBranch.sh' in 'tmp' */
            // $cmd = 'cd '.__DIR__.'/../scripts/; sudo cp -p switchBranch.sh ../../tmp/switchBranch.sh >>'.log::getPathToLog('AbeilleConfig.log').' 2>&1';
            // $cmd = 'cd '.__DIR__."/../scripts/; sudo cp -p switchBranch.sh $tmpDir >>".log::getPathToLog('AbeilleConfig.log').' 2>&1';
            // $cmd = "sudo cp -p ../core/scripts/switchBranch.sh $tmpDir >>".log::getPathToLog('AbeilleConfig.log').' 2>&1';
            $cmd = "sudo cp -p ../core/scripts/switchBranch.sh . >>".log::getPathToLog('AbeilleConfig.log').' 2>&1';
            logDebug("  cmd=$cmd");
            exec($cmd, $output, $exit_code);
            if ($exit_code != 0) {
                $status = -1;
                $error = "ERROR: cp -p switchBranch.sh .";
                logDebug("  $error");
            }

            if ($status == 0) {
                logDebug("LA0");
                gitFetchAll(false);
                logDebug("LA0.1");

                $dStatus = AbeilleTools::pauseDaemons(true); // Stop daemons if running
                logDebug("LA0.2");

                $cmdToExec = "switchBranch.sh $branch \"$prefix\"";
                // $cmd = 'nohup /bin/bash '.__DIR__.'/../../tmp/'.$cmdToExec." >>".log::getPathToLog('AbeilleConfig.log').' 2>&1 &';
                // $cmd = '/bin/bash '.__DIR__.'/../../tmp/'.$cmdToExec." >>".log::getPathToLog('AbeilleConfig.log').' 2>&1';
                // $cmd = "$tmpDir/$cmdToExec >>".log::getPathToLog('AbeilleConfig.log').' 2>&1';
                $cmd = "./$cmdToExec >>".log::getPathToLog('AbeilleConfig.log').' 2>&1';
                logDebug("  cmd=$cmd");
                exec($cmd, $output, $exit_code);
                logDebug("LA1 $exit_code");
                if ($exit_code != 0) {
                    $status = -1;
                    $error = "ERROR: exec switchBranch.sh";
                    logDebug("  $error");
                }

                // TODO: There is something to be revisited there
                // switch done in backbround but daemons are restarted BEFORE switch ended.
                // TODO: Wait for switch end ?
                logDebug("LA3");

                AbeilleTools::pauseDaemons(false, $dStatus); // Restart daemons if were running
            }
logDebug("LA10");

            /* Note: Returning immediately but switch not completed yet. Anyway server side code
            might be completely different after switch */
            ajax::success(json_encode(array('status' => $status, 'error' => $error)));
        }

        /* WARNING: ajax::error DOES NOT trig 'error' callback on client side.
           Instead 'success' callback is used. This means that
           - take care of error code returned
           - convert to JSON since dataType is set to 'json' */
        $error = "AbeilleDbgTmp.ajax.php: No method for action '".init('action')."'";
        throw new Exception($error, -1);
    } catch (Exception $e) {
        /* Catch exeption */
        ajax::error(json_encode(array('status' => $e->getCode(), 'error' => $e->getMessage())));
    }
?>
