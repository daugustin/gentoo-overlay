# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_USE_PEP517=setuptools
PYTHON_COMPAT=( python3_{12..14} )

inherit distutils-r1

DESCRIPTION="Send usage data from your Python code to PostHog"
HOMEPAGE="
	https://github.com/PostHog/posthog-python
	https://pypi.org/project/posthog/
"
SRC_URI="https://github.com/PostHog/posthog-python/archive/refs/tags/posthog-v${PV}.tar.gz -> ${P}.gh.tar.gz"

S="${WORKDIR}/posthog-python-posthog-v${PV}"

LICENSE="MIT"
SLOT="0"
KEYWORDS="~amd64"

# 8.x dropped backoff (retries are built in) and added urllib3.
RDEPEND="
	dev-python/distro[${PYTHON_USEDEP}]
	>=dev-python/requests-2.32.4[${PYTHON_USEDEP}]
	<dev-python/requests-3[${PYTHON_USEDEP}]
	dev-python/typing-extensions[${PYTHON_USEDEP}]
	dev-python/urllib3[${PYTHON_USEDEP}]
"
BDEPEND="
	test? (
		dev-python/django[${PYTHON_USEDEP}]
		dev-python/freezegun[${PYTHON_USEDEP}]
		dev-python/httpx[${PYTHON_USEDEP}]
		dev-python/jsonschema[${PYTHON_USEDEP}]
		dev-python/opentelemetry-sdk[${PYTHON_USEDEP}]
		dev-python/parameterized[${PYTHON_USEDEP}]
		dev-python/pydantic[${PYTHON_USEDEP}]
		dev-python/python-dateutil[${PYTHON_USEDEP}]
		dev-python/zstandard[${PYTHON_USEDEP}]
	)
"

EPYTEST_DESELECT=(
	"posthog/test/test_consumer.py::TestConsumer::test_message_only_error_logs_include_posthog_prefix"
	"posthog/test/test_consumer.py::TestConsumer::test_upload"
	"posthog/test/test_exception_capture.py::test_excepthook"
	"posthog/test/test_feature_flags.py::TestLocalEvaluation::test_load_feature_flags_wrong_key"
)

# - ai/, mcp/: need LLM SDKs and dev-python/{mcp,fastmcp}
# - integrations/: need celery and opentelemetry-instrumentation-*
# - gevent, griffe2md and otel metrics autocapture are not in ::gentoo
EPYTEST_IGNORE=(
	posthog/test/ai/
	posthog/test/integrations/
	posthog/test/mcp/
	posthog/test/test_gevent_compat.py
	posthog/test/test_metrics_autocapture.py
	posthog/test/test_reference_markdown.py
)

EPYTEST_PLUGINS=( pytest-asyncio pytest-bdd )
distutils_enable_tests pytest
