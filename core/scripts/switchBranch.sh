#! /bin/bash

# Switch GIT branch or update current branch only.
# For developper purposes.
# Args = <branchname> [prefix]
#   prefix = Optional line prefix

PREFIX=$2

# NOW=`date +"%Y-%m-%d %H:%M:%S"`
SCRIPT=$(basename $0)
echo "${PREFIX}Starting '${SCRIPT}'"

# Arguments check
if [ $# -lt 1 ]; then
    echo "${PREFIX}= ERROR: Missing branch name !"
    exit 1
fi

NEW_BRANCH=$1

# CUR_BRANCH = Current local branch name (ex: 'master_tcharp38')
# CUR_TRACKING_BRANCH = Current tracking branch (ex: 'master')
# CUR_TRACKING_REPO = Current tracking repo (ex: 'origin')

# Identifying current branch
CUR_BRANCH=`git rev-parse --abbrev-ref HEAD`
CUR_TRACKING_BRANCH=`git rev-parse --abbrev-ref --symbolic-full-name @{u}`
if [ "${CUR_TRACKING_BRANCH}" == "" ]; then
    echo "${PREFIX}= ERROR: 'tracking' branch is not identified."
    exit 2
fi
IFS='/'
read -ra R <<< "${CUR_TRACKING_BRANCH}"
CUR_TRACKING_REPO=${R[0]} # Ex: 'origin'
CUR_TRACKING_BRANCH=${R[1]}
echo "${PREFIX}Info: Current branch: local='${CUR_BRANCH}', remote='${CUR_TRACKING_REPO}/${CUR_TRACKING_BRANCH}'"

# Analyzing requested branch name
NEW_TRACKING_REPO="" # Ex: 'origin'
NEW_TRACKING_BRANCH=""
if [[ "${NEW_BRANCH}" == "remotes/"* ]]; then
    IFS='/'
    read -ra R <<< "${NEW_BRANCH}"
    NEW_TRACKING_REPO=${R[1]} # Ex: 'origin'
    NEW_TRACKING_BRANCH=${R[2]}
fi
echo "${PREFIX}Info: Requested branch: '${NEW_BRANCH}'"

UPDATE_ONLY=0
if [ "${NEW_BRANCH}" == "${CUR_BRANCH}" ]; then
    UPDATE_ONLY=1
    NEW_TRACKING_REPO=${CUR_TRACKING_REPO}
    NEW_TRACKING_BRANCH=${CUR_TRACKING_BRANCH}
fi

# Note: It would be cleaner to stop apache2 first while updating code
#   but can't stop apache2 without stopping this script itself.
#   This leads to dead lock situation with script halted & apache2 too.

# echo "Arret du cron & apache2"
# sudo systemctl stop cron apache2
# if [ $? != 0 ]; then
    # echo "= ERROR"
    # exit 2
# fi
# echo "= OK"

ERROR=0

# This script is started from tmp. Moving to repo root.
cd ../

# Fetch ALL must be done prior to 'switchBranch.sh' call
# echo "${PREFIX}Mise-à-jour (fetch) du repo git local"
# # TODO: Instead of fetch --all might be faster to do fetch on target branch only
# sudo git fetch --all >/dev/null
# if [ $? -ne 0 ]; then
#     echo "${PREFIX}= ERROR"
#     ERROR=2
# else
#     echo "${PREFIX}= OK"
# fi

if [ ${ERROR} -eq 0 ]; then
    # Any local changes ?
    git diff-index --quiet HEAD
    if [ $? -ne 0 ]; then
        # echo "${PREFIX}Info: Local modifications detected !!"
        LOCAL_CHANGES=1
    else
        LOCAL_CHANGES=0
    fi

    if [ ${LOCAL_CHANGES} -ne 0 ]; then
        echo "${PREFIX}Removing local modifications."
        sudo git checkout .
        if [ $? -ne 0 ]; then
            echo "${PREFIX}= ERROR"
            ERROR=3
        else
            echo "${PREFIX}= OK"
        fi
    fi
    # if [ ${LOCAL_CHANGES} -ne 0 ]; then
        # echo "Suppression des modifications locales"
        # sudo git reset --hard ${REMOTE_BRANCH}
        # if [ $? -ne 0 ]; then
            # echo "= ERROR"
            # ERROR=3
        # else
            # echo "= OK"
        # fi
    # else
        # echo "Alignement sur dernier commit"
        # Note: no need to align on last commit here. Done in later step
    # fi

    # Removing untracked files except 2 locals directories:
    # 'tmp' & 'core/config/devices_local'
    echo "${PREFIX}Removing local untracked files."
    sudo sudo git clean -f -d -e tmp/ -e core/config/devices_local/ >/dev/null
    if [ $? -ne 0 ]; then
        echo "${PREFIX}= ERROR: sudo git clean -f -d -e tmp/"
        ERROR=4
    else
        echo "${PREFIX}= OK"
    fi
fi

if [ ${ERROR} -eq 0 ] && [ ${UPDATE_ONLY} -eq 0 ]; then
    echo "${PREFIX}Switching to branch '${NEW_BRANCH}'"

    # NEW_TRACKING_REPO/NEW_TRACKING_BRANCH != CUR_TRACKING_REPO/CUR_TRACKING_BRANCH
    if [[ "${NEW_BRANCH}" == "remotes/"* ]]; then
        # IFS='/'
        # read -ra R <<< "${NEW_BRANCH}"
        # REMOTE_SOURCE=${R[1]} # Ex: 'origin'
        # REMOTE_BRANCH=${R[2]}
        echo "${PREFIX}- Remote branch = ${NEW_TRACKING_BRANCH}"

        # Does the local branch already exists ?
        git show-ref refs/heads/${NEW_TRACKING_BRANCH} >/dev/null
        if [ $? -ne 0 ]; then
            echo "${PREFIX}- Info: Local branch '${NEW_TRACKING_BRANCH}' does not exist."
            sudo git checkout -b ${NEW_TRACKING_BRANCH} ${NEW_TRACKING_REPO}/${NEW_TRACKING_BRANCH}
            if [ $? -ne 0 ]; then
                echo "${PREFIX}= ERROR: During branch ${NEW_TRACKING_BRANCH} creation."
                ERROR=5
            else
                echo "${PREFIX}= OK"
            fi
        else
            echo "${PREFIX}- Info: Branch '${NEW_TRACKING_BRANCH}' already exists."
            # TODO: Ensure local branch has same remote
            sudo git checkout ${NEW_TRACKING_BRANCH}
            if [ $? -ne 0 ]; then
                echo "${PREFIX}= ERROR: sudo git checkout ${NEW_TRACKING_BRANCH}"
                ERROR=6
            else
                echo "${PREFIX}= OK"
            fi
        fi
    else
        NEW_TRACKING_REPO=""
        NEW_TRACKING_BRANCH=""
        # TODO: Ensure local branch has same remote
        sudo git checkout ${NEW_BRANCH}
        if [ $? -ne 0 ]; then
            echo "${PREFIX}= ERROR: sudo git checkout ${NEW_BRANCH}"
            ERROR=7
        else
            echo "${PREFIX}= OK"
        fi
        if [ ${ERROR} -eq 0 ]; then
            CUR_TRACKING_BRANCH=`git rev-parse --abbrev-ref --symbolic-full-name @{u}`
            if [ "${CUR_TRACKING_BRANCH}" == "" ]; then
                echo "${PREFIX}= ERROR: Remote branch cannot be identified."
                ERROR=7
            else
                IFS='/'
                read -ra R <<< "${CUR_TRACKING_BRANCH}"
                NEW_TRACKING_REPO=${R[0]} # Ex: 'origin'
                NEW_TRACKING_BRANCH=${R[1]}
            fi
        fi
    fi
fi

# Aligning on latest commit of current branch
if [ ${ERROR} -eq 0 ]; then
    echo "${PREFIX}Switching to last commit"
    sudo git reset --hard ${NEW_TRACKING_REPO}/${NEW_TRACKING_BRANCH}
    if [ $? -ne 0 ]; then
        echo "${PREFIX}= ERROR: sudo git reset --hard ${NEW_TRACKING_REPO}/${NEW_TRACKING_BRANCH}"
        ERROR=8
    else
        echo "${PREFIX}= OK"
    fi
fi

# Why do we have to do that ?
# Restarting apache2 seems to kill pending ajax 'switchBranch' request.
# echo "${PREFIX}Restarting cron & apache2"
# sudo systemctl restart cron apache2
# if [ $? -ne 0 ]; then
#     echo "${PREFIX}= ERROR: sudo systemctl restart cron apache2"
#     exit 9
# else
#     echo "${PREFIX}= OK"
# fi

# TODO: Unused so far but to move to /tmp/jeedom/Abeille
# touch tmp/switchBranch.done
exit ${ERROR}
