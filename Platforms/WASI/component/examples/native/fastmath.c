/* A C extension module, built into the component. */

#include "Python.h"

static PyObject *
gcd(PyObject *Py_UNUSED(module), PyObject *args)
{
    unsigned long long a, b;
    if (!PyArg_ParseTuple(args, "KK:gcd", &a, &b)) {
        return NULL;
    }
    while (b != 0) {
        unsigned long long rest = a % b;
        a = b;
        b = rest;
    }
    return PyLong_FromUnsignedLongLong(a);
}

static PyMethodDef methods[] = {
    {"gcd", gcd, METH_VARARGS, "Greatest common divisor."},
    {NULL, NULL, 0, NULL},
};

static struct PyModuleDef module = {
    PyModuleDef_HEAD_INIT,
    .m_name = "fastmath",
    .m_methods = methods,
};

PyMODINIT_FUNC
PyInit_fastmath(void)
{
    return PyModuleDef_Init(&module);
}
