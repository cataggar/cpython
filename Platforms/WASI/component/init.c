/* Starts Python inside a component, with every module frozen into it. */

#include "Python.h"

extern const struct _frozen component_frozen_modules[];
extern struct _inittab component_extensions[];

static void _Py_NO_RETURN
exit_status(PyStatus status, PyConfig *config)
{
    PyConfig_Clear(config);
    Py_ExitStatusException(status);
}

static void
start_python(int argc, char **argv, int site_import)
{
    PyPreConfig preconfig;
    PyPreConfig_InitIsolatedConfig(&preconfig);
    preconfig.utf8_mode = 1;
    PyStatus status = Py_PreInitialize(&preconfig);
    if (PyStatus_Exception(status)) {
        Py_ExitStatusException(status);
    }

    PyImport_FrozenModules = component_frozen_modules;
    if (PyImport_ExtendInittab(component_extensions) < 0) {
        Py_ExitStatusException(PyStatus_NoMemory());
    }

    PyConfig config;
    PyConfig_InitIsolatedConfig(&config);
    config.parse_argv = 0;
    config.pathconfig_warnings = 0;
    config.use_frozen_modules = 1;
    config.write_bytecode = 0;
    config.site_import = site_import;
    /* Leave sys.path empty: nothing is loaded from the file system. */
    config.module_search_paths_set = 1;
    if (argc > 0) {
        status = PyConfig_SetBytesArgv(&config, argc, argv);
        if (PyStatus_Exception(status)) {
            exit_status(status, &config);
        }
    }
    status = Py_InitializeFromConfig(&config);
    if (PyStatus_Exception(status)) {
        exit_status(status, &config);
    }
    PyConfig_Clear(&config);
}

#ifdef COMPONENT_COMMAND

int
main(int argc, char **argv)
{
    start_python(argc, argv, 1);
    int exitcode = 0;
    if (PyImport_ImportFrozenModule("__main__") <= 0) {
        /* This exits if the exception is SystemExit. */
        PyErr_Print();
        exitcode = 1;
    }
    if (Py_FinalizeEx() < 0) {
        exitcode = 120;
    }
    return exitcode;
}

#else

/* In the generated glue. */
extern PyObject *component_call_import(size_t index, PyObject *args);

static PyObject *
call(PyObject *Py_UNUSED(module), PyObject *args)
{
    Py_ssize_t index;
    PyObject *params;
    if (!PyArg_ParseTuple(args, "nO!:call", &index, &PyTuple_Type, &params)) {
        return NULL;
    }
    /* A negative index becomes one that is too large. */
    return component_call_import((size_t)index, params);
}

static PyMethodDef wit_methods[] = {
    {"call", call, METH_VARARGS, NULL},
    {NULL, NULL, 0, NULL},
};

static struct PyModuleDef wit_module = {
    PyModuleDef_HEAD_INIT,
    .m_name = "_wit_component",
    .m_methods = wit_methods,
};

static PyObject *
init_wit_module(void)
{
    return PyModuleDef_Init(&wit_module);
}

void _Py_NO_RETURN
component_fail(const char *name)
{
    fprintf(stderr, "%s() failed, so the component cannot continue\n", name);
    abort();
}

PyObject *
component_app(void)
{
    static PyObject *app;
    if (app != NULL) {
        return app;
    }
    if (PyImport_AppendInittab("_wit_component", init_wit_module) < 0) {
        return NULL;
    }
    /* Importing site would read directories, and a WIT function that is not
       async is not allowed to wait for that. */
    start_python(0, NULL, 0);
    app = PyImport_ImportModule(COMPONENT_APP);
    if (app == NULL) {
        PyErr_Print();
        return NULL;
    }
    /* Each call takes the GIL again. */
    PyEval_SaveThread();
    return app;
}

#endif
