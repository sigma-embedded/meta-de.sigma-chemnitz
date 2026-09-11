### --*- make -*--

## bitbake-setup configuration file; must be defined to enable targets
BITBAKE_SETUP_CONF ?=

## used executables
JQ ?=				jq
BITBAKE_SETUP ?=		${BITBAKE_DIR}/bin/bitbake-setup

BITBAKE_SETUP_VARIANT ?=	${MACHINE}

BITBAKE_SETUP_BUILDS_DIR ?=	${top_srcdir}/bitbake-builds
BITBAKE_SETUP_TMPDIR =		${BITBAKE_SETUP_BUILDS_DIR}/.tmp

BITBAKE_SETUP_FRAGMENTS ?= \
	de.sigma-chemnitz.core/global-config \
	de.sigma-chemnitz.core/sstate-server \
	$(if ${CI},,de.sigma-chemnitz.core/emit-buildvars) \
	de.sigma-chemnitz.core/ci-local \

BITBAKE_SETUP_FOREIGN_LAYERS ?= \
	de.sigma-chemnitz.core \
	de.sigma-chemnitz.${PROJECT}

JQ_BITBAKE_SETUP_ARGS  = \
	--arg top_bspdir '$(if ${top_bspdir},${top_bspdir},${top_srcdir})' \
	--arg meta_sigma_dir '$(abspath ${META_SIGMA_DIR})' \
	--arg meta_project_dir '$(abspath $(patsubst %.core,%.${PROJECT},${META_SIGMA_DIR}))' \

_bitbake_setup_fragments =	$(call bitbake_jq_stringlist,${BITBAKE_SETUP_FRAGMENTS})
_bitbake_setup_foreign_layers = $(call bitbake_jq_stringlist,${BITBAKE_SETUP_FOREIGN_LAYERS})

## do not use single quotes (') here!
JQ_BITBAKE_SETUP_FILTER_CORE = \
	$(if ${_bitbake_setup_fragments},\
	  (.["bitbake-setup"].configurations[]["oe-fragments"] += [ ${_bitbake_setup_fragments} ] ) |) \

## filter used for foreign projects which do not include sigma-chemnitz
## core layer and have a dedicated local development layer
JQ_BITBAKE_SETUP_FILTER_FOREIGN = \
	(.sources += {"de.sigma-chemnitz.core": {"local": {"path": $$meta_sigma_dir}}}) | \
	(.sources += {"de.sigma-chemnitz.${PROJECT}": {"local": {"path": $$meta_project_dir}}}) | \
	$(if ${_bitbake_setup_foreign_layers},\
	  (.["bitbake-setup"].configurations[]["bb-layers"] += [ ${_bitbake_setup_foreign_layers} ] ) |) \

JQ_BITBAKE_SETUP_FILTER = \
	${JQ_BITBAKE_SETUP_FILTER_CORE}

JQ_BITBAKE_SETUP = ${JQ_BITBAKE_SETUP_ARGS} '${JQ_BITBAKE_SETUP_FILTER} ( . )'

## place the setup into BITBAKE_SETUP_BUILDS_DIR; else, it would be
## created always in $PWD/bitbake-builds
BITBAKE_SETUP_SETTINGS = \
	--setting default top-dir-prefix '$(patsubst %/,%,$(dir $(abspath ${BITBAKE_SETUP_BUILDS_DIR})))' \
	--setting default top-dir-name '$(notdir $(abspath ${BITBAKE_SETUP_BUILDS_DIR}))' \

BITBAKE_SETUP_INIT_ARGS = \
	--non-interactive \

BITBAKE_SETUP_INIT_CHOICES ?=

## 'update' is executed with stdin from /dev/null and can not ask; it creates
## a backup of the old configuration
BITBAKE_SETUP_UPDATE_ARGS ?= \
	--update-bb-conf yes \


### utilities

comma := ,

## $(call bitbake_setup_init,<cfg_file>,<variant>[,<choices>])
define bitbake_setup_init
${BITBAKE_SETUP} ${BITBAKE_SETUP_SETTINGS} init ${BITBAKE_SETUP_INIT_ARGS} \
	--setup-dir-name '$2' '$1' '$2' \
	$(if $3,$3,${BITBAKE_SETUP_INIT_CHOICES}) \

endef

## $(call bitbake_setup_update,<variant>)
define bitbake_setup_update
${BITBAKE_SETUP} update ${BITBAKE_SETUP_UPDATE_ARGS} \
	< /dev/null \
	--setup-dir '${BITBAKE_SETUP_BUILDS_DIR}/$1' \

endef

define bitbake_jq_stringlist
$(subst ${} ${},${comma} ,$(foreach f,$1,"$f"))
endef

### rules

all:

ifneq (${BITBAKE_SETUP_CONF},)

## this overrides the setup from 'defs.mk'; top_builddir should not be
## expanded before this .mk is included
top_builddir =		$(abspath ${BITBAKE_SETUP_BUILDS_DIR}/${BITBAKE_SETUP_VARIANT})

clean:	bitbake-setup-clean
info:	bitbake-setup-info

bitbake-setup-clean:	FORCE
	rm -rf ${BITBAKE_SETUP_BUILDS_DIR}

bitbake-setup-init:	${BITBAKE_SETUP_TMPDIR}/bitbake-setup-init.stamp

bitbake-setup-update:	${BITBAKE_SETUP_TMPDIR}/bitbake-setup-update.stamp



bitbake-setup-info:	FORCE
	@printf "bitbake-setup:\n"
	@printf "  %20s: %s\n" "CONF"    '${BITBAKE_SETUP_CONF}'
	@printf "  %20s: %s\n" "VARIANT" '${BITBAKE_SETUP_VARIANT}'

else				# BITBAKE_SETUP_CONF

bitbake-setup-clean bitbake-setup-init bitbake-setup-update:
	@echo "BITBAKE_SETUP_CONF not set" >&2
	@exit 1

endif				# BITBAKE_SETUP_CONF

### worker + helper rules

${BITBAKE_SETUP_TMPDIR}/config.conf.json:		\
		${BITBAKE_SETUP_CONF} ${MAKEFILE_LIST}	\
		| ${BITBAKE_SETUP_TMPDIR}/.dirstamp
	${JQ} ${JQ_BITBAKE_SETUP} < '$<' > '$@'

${BITBAKE_SETUP_TMPDIR}/bitbake-setup-init.stamp:	\
		${BITBAKE_SETUP_TMPDIR}/config.conf.json
	$(call bitbake_setup_init,$<,${BITBAKE_SETUP_VARIANT})
	@touch '$@'

${BITBAKE_SETUP_TMPDIR}/bitbake-setup-update.stamp:	\
		${BITBAKE_SETUP_TMPDIR}/config.conf.json ${MAKEFILE_LIST}
	$(call bitbake_setup_update,${BITBAKE_SETUP_VARIANT})
	@touch '$@'

${BITBAKE_SETUP_TMPDIR}/.dirstamp:
	install -d '${@D}'
	@touch '$@'

.SECONDARY:	${BITBAKE_SETUP_TMPDIR}/config.conf.json
.SECONDARY:	${BITBAKE_SETUP_TMPDIR}/bitbake-setup-init.stamp
.SECONDARY:	${BITBAKE_SETUP_TMPDIR}/bitbake-setup-update.stamp

.PHONY:		FORCE
FORCE:
