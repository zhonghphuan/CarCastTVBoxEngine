#include <Python.h>

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    PyConfig config;
    PyConfig_InitIsolatedConfig(&config);
    config.site_import = 0;
    config.write_bytecode = 0;
    config.module_search_paths_set = 1;
    wchar_t *library = Py_DecodeLocale(argv[1], NULL);
    if (library == NULL) return 3;
    PyStatus status = PyWideStringList_Append(&config.module_search_paths, library);
    PyMem_RawFree(library);
    if (!PyStatus_Exception(status)) status = Py_InitializeFromConfig(&config);
    PyConfig_Clear(&config);
    if (PyStatus_Exception(status)) {
        fprintf(stderr, "CPython initialization: %s\n", status.err_msg ? status.err_msg : "unknown error");
        return 4;
    }
    int result = PyRun_SimpleString(
        "import json, platform\n"
        "class Spider:\n"
        "    def searchContent(self, keyword):\n"
        "        return {'list': [{'vod_id': 'fixture', 'vod_name': keyword}]}\n"
        "result_json = json.dumps({'python': platform.python_version(), "
        "'catalog': Spider().searchContent('CarCast local fixture')})\n"
    );
    if (result == 0) {
        PyObject *main_module = PyImport_AddModule("__main__");
        PyObject *json = main_module == NULL ? NULL : PyObject_GetAttrString(main_module, "result_json");
        const char *text = json == NULL ? NULL : PyUnicode_AsUTF8(json);
        FILE *proof = text == NULL ? NULL : fopen(argv[2], "w");
        if (proof == NULL) result = -1;
        else { fprintf(proof, "%s\n", text); fclose(proof); }
        Py_XDECREF(json);
    }
    return Py_FinalizeEx() < 0 || result != 0 ? 5 : 0;
}
