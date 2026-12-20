#ifndef TVBOX_PYTHON_BRIDGE_H
#define TVBOX_PYTHON_BRIDGE_H

// The host reads its code from hostPath. The caller owns the response.
char *CarCastTVBoxPythonRequest(const char *frameworkPath, const char *pythonHome,
                               const char *hostPath, const char *request);

#endif
