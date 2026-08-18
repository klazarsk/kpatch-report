#!/bin/bash
#
# Kernel-Kpatch Support Report Generator
# Red Hat, LLC
# Author: Kimberly Lazarski klazarsk@redhat.com
#

unset optWiki;
dbgEcho="true"
rexIso9660="^[0-9]{4}-[0-9]{2}-[0-9]{2}$"
strOs="$(sed -n '/^NAME=/ { s/^NAME="\(.*\)"/\1/; s/^NAME=\(.*\)/\1/; h; }; /^VERSION_ID=/ { s/^VERSION_ID="\(.*\)"/\1/; s/^VERSION_ID=\(.*\)/\1/; G; s/\(.*\)\n\(.*\)/\2 \1/p; }' /etc/os-release)"
#strOs="$(sed -n '/^NAME=/ { s/^NAME="\(.*\)"/\1/; h; }; /^VERSION_ID=/ { s/^VERSION_ID="\(.*\)"/\1/; G; s/\(.*\)\n\(.*\)/\2 \1/p; }' /etc/os-release)"
cmdLine="${0} ${@}";


fileOutput="${strOs// /_}.txt"
#########################
#
# Setting formatting tags
otagBold="\e[1m";
ctag="\e[0m";
otagRed='\e[0;31m';
otagRevRed='\e[0;101m';
otagUline="\e[4m";
otagItal="\e[3m";
#########################

fnDebug()
{
    dbgEcho="echo";
    dbgSleep="sleep";
}

fnHelp() {

if [ ! -z "${strError}" ] ;
then
  echo -e "${otagRed}${strError}${ctag}\n";
  echo -e "${otagBold}Command line:${ctag} ${cmdLine}";
  read -n 1 -s -r -p "Press any key to continue...";
fi;

echo -e "

${otagBold}kpatch-report help${ctag}


This utility is designed to query the repository for all kpatches, and identify the kernels they support. 

WARNING: This utility does not break out all of the individual kernel versions; that will be fixed later. 

Usage: 

kpatch-report.sh --output [filename]

\t${otagBold}-o [filename], --output [filename]${ctag}
\t\tDirect the output to the specified filename

\t-c, --confluence
\t\tGenerate tables in Confluence wiki markup format.

\t-d, --debug
\t\tGenerate some debug output

\t-h, --help
\t\t Display this screen
"
exit 0;
}


###############################
# Since user gave us stuff to do, let's process arguments. Party on!
while [ "${1}" != "" ] ;
do
  case $1 in
    -D | --debug )  fnDebug;
    ;;    -c | --confluence ) optConfluence=1;
      $dbgEcho "confluencing...";
    ;;
    -e | --expandmacro ) optExpand=1;
      $dbgEcho "expanding...";
    ;;
    -i | --ignoreolder ) shift;
      dtIgnoreOlder="${1}";
      if ! [[ "${dtIgnoreOlder}" =~ ${rexIso9660} ]];
      then
        strError="--expireolder error: ${dtIgnoreOlder} is not in the correct YYYY-MM-DD format.";
        fnHelp;
      fi
      # 2. Check if it is a real, valid date (e.g., Feb 31 is invalid)
      # Use 'date -d' and check its exit status. Redirect output to /dev/null
      if ! date -d ${dtIgnoreOlder} >/dev/null 2>&1;
      then
        strError="--expireolder error: ${dtIgnoreOlder} is an ISO9660-format date string but an invalid date value (e.g., Feb 31).";
        fnHelp;
      fi

      if [[ "${dtIgnoreOlder}" -lt "${dtEpoch}" ]];
      then
        strError="--expireolder error:  ${dtIgnoreOlder} is before the Unix epoch (1970-01-01)."
        fnHelp;
      fi
    ;;
    -m | --mediawiki ) optMediaWiki=1;
      echo "mediawikiing..."
    ;;
    -o | --output ) shift;
      fileOutput="${1}";
    ;;
    -x | --exclude ) shift;
      dtExclude="${1}";
    ;;
    -h | --help )
      fnHelp;
    ;;
  esac;
shift;
done;

if [ ! -z "${fileOutput}" ];
then
  exec 3>&1;
  exec > >(tee "${fileOutput}");
fi;

#_# MediaWiki (Wikipedia) table markdown example for reference
#_# {| class="wikitable"
#_# ! Heading 1 !! Heading 2 !! Heading 3
#_# |-
#_# | Row1Column1 || Row1Column2 || Row1Column3
#_# |-
#_# | Row2Column1 || Row2Column2 || Row2Column3
#_# |}


if [[ ${optMediaWiki} -eq 1 ]];
then
  if [[ ${optConfluence} -eq 1 ]];
  then
    echo "ERROR: --confluence and --mediawiki are mutually-exclusive options." >&2;
    exit 1;
  else
    fmtOpenTable="{expand: Kpatches for kernel version ${kernel%-}}\n{|\n";
    fmtOpenHeading="! ";
    fmtHeadingCell=" | ";
    fmtOpenRow="|-\n| ";
    fmtCellSeparator=" || ";
    fmtCloseTable="|}\n{expand}";
  fi;
  if [[ ${optExpand} -eq 1 ]];
  then
    echo "ERROR: --expand can only be used with the --confluence option." >&2;
    exit 1;
  fi;
fi;

#_# Confluence table markdown example for reference (including the expand-twisty macro feature)
#_# {expand: Twisty Title Text  }
#_# || Heading 1 || Heading 2 || Heading 3 ||
#_# | Row1Column1 | Row1Column2 | Row1Column3 |
#_# | Row2Column1 | Row2Column2 | Row2Column3 |
#_# {expand}

if [[ ${optConfluence} -eq 1 ]];
then
  if [[ ${optMediaWiki} -eq 1 ]];
  then
    echo "ERROR: --confluence and --mediawiki are mutually-exclusive options." >&2;
    exit 1;
  else
    if [[ ${optExpand} -eq 1 ]];
    then
      fmtOpenTable="{expand: Kpatches for kernel version ${kernel%-}}\n";
      fmtCloseTable="{expand}";
    else
      fmtOpenTable="";
      fmtCloseTable="";
    fi;
    fmtHeading2="## "
    fmtOpenHeading="|| ";
    fmtHeadingCell=" || ";
    fmtCloseHeading=" || || || ||";
    fmtOpenRow="| ";
    fmtCellSeparator=" | ";
    fmtCloseRow=" |";
  fi;
fi;

echo "List of kpatch-supported kernels and kpatches for ${strOs}:";


for kernel in $(dnf repoquery kpatch-patch* 2>/dev/null | grep -vE 'Updating|Not|Subscription' | sed -E 's/(.*-[0-9].*[0-9])-[0-9]*:.*/\1/g ; s/\./_/g' | sort -u | sed -e 's/_/\./g ; s/kpatch-patch-//g' | sort -V);
do
  if [[ ! "${kernel}" =~ "-[0-9]+$" ]];
  then
      kernel="${kernel}-";
  fi;
  strRowHeading="${fmtOpenTable}${fmtOpenHeading}Kpatches for Kernel version ${kernel%-}${fmtCloseHeading}";
  $dbgEcho -e "\t\t(querying for kpatch-patch-${kernel//./_}* )" ;
  strRowTitles="${fmtOpenHeading}Package Name${fmtHeadingCell}Version${fmtHeadingCell}Build Date${fmtHeadingCell}Advisories${fmtCloseHeading}";
  for kpatch in $(dnf repoquery kpatch-patch-${kernel//./_}* 2>/dev/null | grep -vE 'Updating|Not|Subscription' | grep kpatch);
  do
    $dbgEcho -e "\nLine ${LINENO}: getting ${kpatch}..." >&2 ;
    strRow="${fmtOpenRow}${kpatch}${fmtCellSeparator}$(dnf repoquery --queryformat $'%{name}:%{version}fmtCellSeparator%{buildtime}' ${kpatch} 2>/dev/null | sed "s@fmtCellSeparator@${fmtCellSeparator}@; /.*Subscription/d; s/ [0-9][0-9]:[0-9][0-9]//")";
    $dbgEcho -e "\nLine ${LINENO}: getting the build date for ${kpatch}..." >&2;
    dtBuild="$(echo "${strRow}" | grep -oP "[0-9]{4}-[0-9]{2}-[0-9]{2}")"
    if [[ $(date -d "${dtBuild}" +%s) -gt "$(date -d "${dtIgnoreOlder}" +%s)"  ]];
    then
      strRow+="${fmtCellSeparator}$(dnf repoquery --changelog "${kpatch}" 2>/dev/null | grep -o -E "CVE-[0-9]{4}-[0-9]+" | sort -u | tr '\n' ';' | sed -E 's/;\s*$//; s/;/, /g')${fmtCloseRow}";
      arrRows+=("${strRow}\n");
    fi;
  done;
  $dbgEcho "#arrRows = ${#arrRows[@]}" >2;
  if [[ "${#arrRows[@]}" -gt 0 ]];
  then
    echo -e "${strRowHeading}";
    echo -e "${strRowTitles}";
    printf "%b" "${arrRows[@]}";
    echo -e "${fmtCloseTable}";
  fi;
  unset arrRows;
done;

if [ ! -z "${fileOutput}" ];
then
  1>&3 3>&- ;
fi;


if [[ ${optExpand} -eq 1 ]];
then
  sed -i -Ee '/Package|kpatch-patch/! s/^(\|{2})(.*)(\|{2})$/{expand:\2}\n\1\2\3/g' "${fileOutput}" ;
  sed -i -zEe 's/\|\n\n/|\n{expand}\n\n/g' "${fileOutput}" ;
fi;
