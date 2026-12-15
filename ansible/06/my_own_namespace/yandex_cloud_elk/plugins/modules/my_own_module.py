#!/usr/bin/python
# -*- coding: utf-8 -*-
# Copyright: (c) Netology homework
# GNU General Public License v3.0+

from __future__ import absolute_import, division, print_function

__metaclass__ = type

DOCUMENTATION = r'''
---
module: my_own_module
short_description: Create or update a UTF-8 text file
version_added: "1.0.0"
description:
  - Creates a text file at the requested path, or updates it when content differs.
options:
  path:
    description: Destination file path on the managed host.
    type: path
    required: true
  content:
    description: UTF-8 text to write to the destination.
    type: str
    required: true
author:
  - Netology student
'''

EXAMPLES = r'''
- name: Write a greeting
  my_own_namespace.yandex_cloud_elk.my_own_module:
    path: /tmp/greeting.txt
    content: Hello, Ansible!
'''

RETURN = r'''
path:
  description: Destination file path.
  returned: always
  type: str
  sample: /tmp/greeting.txt
'''

from ansible.module_utils.basic import AnsibleModule


def run_module():
    module = AnsibleModule(
        argument_spec={
            'path': {'type': 'path', 'required': True},
            'content': {'type': 'str', 'required': True, 'no_log': False},
        },
        supports_check_mode=True,
    )
    path = module.params['path']
    content = module.params['content']
    result = {'changed': False, 'path': path}

    try:
        current = None
        try:
            with open(path, 'r', encoding='utf-8', newline='') as destination:
                current = destination.read()
        except FileNotFoundError:
            pass
        except OSError as exc:
            module.fail_json(msg='Unable to read destination: {0}'.format(exc), **result)

        if current == content:
            module.exit_json(**result)
        result['changed'] = True
        if not module.check_mode:
            try:
                with open(path, 'w', encoding='utf-8', newline='') as destination:
                    destination.write(content)
            except OSError as exc:
                module.fail_json(msg='Unable to write destination: {0}'.format(exc), **result)
        module.exit_json(**result)
    except UnicodeError as exc:
        module.fail_json(msg='Destination is not valid UTF-8: {0}'.format(exc), **result)


def main():
    run_module()


if __name__ == '__main__':
    main()
