#pragma once

// The module builder derives this include and class name from metadata.json.
// Keep the implementation in the named backend while exposing that stable
// generated-plugin boundary.
#include "LogosControlBackend.h"

using LogosControlUiBackend = LogosControlBackend;
