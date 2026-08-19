#!/bin/bash
#
# Kernel-Kpatch Support Report Generator
# Red Hat, LLC
# Author: Kimberly Lazarski klazarsk@redhat.com
#
#CHANGELOG:
# 2026-08-18:
# Added REST API calls to pull release date
# * Fleshed out help screen
# * Added formatting to help screen
# Improved confluence formatting (still not quite right - Heading2 still requires manual update in confluence)
# Filtered out kernels which only have 0-[01] kpatch-patch "placeholder" releases
# Fixed bug where report generated no output when no "--ignoreolder" was specified
# * Removed remainder of original expand-twisty macro markup code (was resulting in nested expand macros,
#

unset optWiki;
dbgEcho="true"
rexIso9660="^[0-9]{4}-[0-9]{2}-[0-9]{2}$"
cmdLine="${0} ${@}";
dtEpoch=$(date -d "1970-01-01" +%s)

#########################
#
# Set the default output filename if no output is specified:

strOs="$(sed -n '/^NAME=/ { s/^NAME="\(.*\)"/\1/; s/^NAME=\(.*\)/\1/; h; }; /^VERSION_ID=/ { s/^VERSION_ID="\(.*\)"/\1/; s/^VERSION_ID=\(.*\)/\1/; G; s/\(.*\)\n\(.*\)/\2 \1/p; }' /etc/os-release)"
fileOutput="${strOs// /_}.txt";
#
#########################
#
# Setting formatting tags
otagBold="\e[1m";
ctag="\e[0m";
otagRed='\e[0;31m';
otagRevRed='\e[0;101m';
otagUline="\e[4m";
otagItal="\e[3m";
fmtHeading1="\nh1. "
fmtHeading2="\nh2. "
#
#########################
#
# Setting table-specific formatting tags
fmtOpenTable="";
fmtCloseTable="";
fmtOpenHeading="--- ";
fmtHeadingCell=",";
fmtCloseHeading=" ---";
fmtOpenRow="";
fmtCellSeparator=",";
fmtCloseRow="";
#
#########################
#
# Get all patches regardless of date by defaults
dtIgnoreOlder=1990-01-01;
#
#########################

fnDebug()
{
    dbgEcho="echo";
    dbgSleep="sleep";
}

fnGetKpatchReleaseDate() {
  API_URL="https://access.redhat.com/hydra/rest/securitydata/csaf.json?package=kpatch-patch&per_page=2000";

  $dbgEcho "Scanning Red Hat Advisories for exact RPM match: ${kpatch}...";

  curl -s "$API_URL" | jq -r --arg pkg "${kpatch}" '
    .[]? |
    select(.released_packages != null) |
    select(any(.released_packages[]; contains($pkg))) |
    "Release Date: \(.released_on | split("T")[0])\nAdvisory: \(.RHSA)\nMatched Packages:\n\(.released_packages[] | select(contains($pkg)) | "  - \(.)")\n---"
  ' | awk '$1 == "Release" && $2 == "Date:" {print $3}';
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

Usage: 

kpatch-report.sh --output [filename]

\t${otagBold}-o [filename], --output [filename]${ctag}

\t\tDirect the output to the specified filename. Output defaults to FULL_DISTRIBUTION_NAME_VERSION.txt.

\t${otagBold}-c, --confluence${ctag}

\t\tGenerate tables in Confluence wiki markdown format.

\t${otagBold}-e, --expandmacro${ctag}

\t\tGenerate tables wrapped in the expand-twisty macro for improved readability of longer lists.
\t\tThis feature applies only to confluence.

\t${otagBold}-m, --mediawiki${ctag}

\t\tGenerate tables with MediaWiki markdown format. (MediaWiki is the same code base that Wikipedia uses)


\t${otagBold}-i, --ignoreolder [YYYY-MM-DD]${ctag}

\t\tExclude kpatch-patch release older than the specified date (date must be in ISO8601 format). Releases
\t\tas of the --ignoreolder date and newer (INCLUSIVE of the ignoreolder date) will be reported.

\t${otagBold}-D, --debug${ctag}

\t\tGenerate some debug output (since bash's +x facility is overly noisy)

\t${otagBold}-h, --help${ctag}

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
      if [[ ! "${dtIgnoreOlder}" =~ [0-9]{4}-[0-9]{2}-[0-9]{2} ]];
      then
        strError="--expireolder error: ${dtIgnoreOlder} is not in the correct YYYY-MM-DD format.";
        fnHelp;
      fi;
      # 2. Check if it is a real, valid date (e.g., Feb 31 is invalid)
      # Use 'date -d' and check its exit status. Redirect output to /dev/null
      if ! date -d ${dtIgnoreOlder} >/dev/null 2>&1;
      then
        strError="--expireolder error: ${dtIgnoreOlder} is an ISO9660-format date string but an invalid date value (e.g., Feb 31).";
        fnHelp;
      fi;

      if [[ "$(date -d "${dtIgnoreOlder}" +%s)" -lt "${dtEpoch}" ]];
      then
        strError="--expireolder error:  ${dtIgnoreOlder} is before the Unix epoch (1970-01-01).";
        fnHelp;
      fi;
    ;;
    -m | --mediawiki ) optMediaWiki=1;
      echo "mediawikiing..."
    ;;
    -o | --output ) shift;
      fileOutput="${1}";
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
    fmtOpenTable="{|\n";
    fmtOpenHeading="! ";
    fmtHeadingCell=" | ";
    fmtOpenRow="|-\n| ";
    fmtCellSeparator=" || ";
    fmtCloseTable="|}\n";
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
      fmtOpenTable="{expand: Kpatches for kernel version ";
      fmtOpenTableTail="}\n"
      fmtCloseTable="{expand}";
    else
      fmtOpenTable="";
      fmtOpenTableTail="";
      fmtCloseTable="";
    fi;
    fmtHeading2="## "
    fmtOpenHeading="|| ";
    fmtHeadingCell=" || ";
    fmtCloseHeading=" || || || || ||";
    fmtOpenRow="| ";
    fmtCellSeparator=" | ";
    fmtCloseRow=" |";
  fi;
fi;

echo -e "${fmtHeading2}List of kpatch-supported kernels and kpatches for ${strOs}:\n";

for kernel in $(dnf repoquery kpatch-patch* 2>/dev/null | grep -vE 'Updating|Not|Subscription' | sed -E 's/(.*-[0-9].*[0-9])-[0-9]*:.*/\1/g ; s/\./_/g' | sort -u | sed -e 's/_/\./g ; s/kpatch-patch-//g' | sort -V);
do
  if [[ ! "${kernel}" =~ "-[0-9]+$" ]];
  then
      kernel="${kernel}-";
  fi;
  strRowHeading="${fmtOpenTable}Kpatches for kernel version ${kernel%-}${fmtOpenTableTail}${fmtOpenHeading}Kpatches for Kernel version ${kernel%-}${fmtCloseHeading}";
  $dbgEcho -e "\t\t(querying for kpatch-patch-${kernel//./_}* )" ;
  strRowTitles="${fmtOpenHeading}Package Name${fmtHeadingCell}Version${fmtHeadingCell}Build Date${fmtHeadingCell}Release Date${fmtHeadingCell}Advisories${fmtHeadingCell% }";
  for kpatch in $(dnf repoquery kpatch-patch-${kernel//./_}* 2>/dev/null | grep -vE 'Updating|Not|Subscription' | grep kpatch);
  do
    $dbgEcho kpatch=${kpatch};
    if [[ ! "${kpatch}" =~ .*:0-[0-9]\.el[0-9]*.* ]];
    then
      $dbgEcho -e "\nLine ${LINENO}: getting ${kpatch}..." >&2 ;
      strRow="${fmtOpenRow}${kpatch}${fmtCellSeparator}$(dnf repoquery --queryformat $'%{name}:%{version}fmtCellSeparator%{buildtime}' ${kpatch} 2>/dev/null | sed "s@fmtCellSeparator@${fmtCellSeparator}@; /.*Subscription/d; s/ [0-9][0-9]:[0-9][0-9]//")";
      $dbgEcho -e "\nLine ${LINENO}: getting the build date for ${kpatch}..." >&2;
      dtBuild="$(echo "${strRow}" | grep -oP "[0-9]{4}-[0-9]{2}-[0-9]{2}")";
      if [[ $(date -d "${dtBuild}" +%s) -gt "$(date -d "${dtIgnoreOlder}" +%s)"  ]];
      then
        $dbgEcho -e "\nLine ${LINENO}: getting the release date for ${kpatch}..." >&2;
        strRow+="${fmtCellSeparator}$(fnGetKpatchReleaseDate)";
        strRow+="${fmtCellSeparator}$(dnf repoquery --changelog "${kpatch}" 2>/dev/null | grep -o -E "CVE-[0-9]{4}-[0-9]+" | sort -u | tr '\n' ';' | sed -E 's/;\s*$//; s/;/, /g')${fmtCloseRow}";
        arrRows+=("${strRow}\n");
      fi;
    fi;
  done;
  $dbgEcho "#arrRows = ${#arrRows[@]}" >2;
  if [[ "${#arrRows[@]}" -gt 0 ]];
  then
    echo -e "${strRowHeading}";
    echo -e "${strRowTitles}";
    printf "%b" "${arrRows[@]}";
    echo -e "${fmtCloseTable}\n";
  fi;
  unset arrRows;
done;

if [ ! -z "${fileOutput}" ];
then
  1>&3 3>&- ;
fi;

exit 0;
