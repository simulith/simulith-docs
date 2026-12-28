'use strict';

const { describe, it, beforeEach, afterEach } = require('node:test');
const assert = require('node:assert/strict');

const ServerlessSimulithPlugin = require('./index.js');

function makeServerless(service = {}) {
  return {
    service: {
      provider: { name: 'aws', stage: 'dev' },
      custom: {
        simulith: {
          stages: ['dev'],
          endpoint: 'http://127.0.0.1.sslip.io:4566',
        },
      },
      ...service,
    },
    pluginManager: { hooks: {} },
    cli: { log: () => {} },
    getProvider: () => ({ sdk: { config: {} }, request: () => {} }),
  };
}

describe('ServerlessSimulithPlugin.isActive', () => {
  const saved = {};

  beforeEach(() => {
    for (const key of [
      'SIMULITH',
      'AWS_PROFILE',
      'AWS_ENDPOINT_URL',
    ]) {
      saved[key] = process.env[key];
      delete process.env[key];
    }
  });

  afterEach(() => {
    for (const [key, val] of Object.entries(saved)) {
      if (val === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = val;
      }
    }
  });

  it('does not activate from custom.simulith.endpoint alone', () => {
    const plugin = new ServerlessSimulithPlugin(
      makeServerless(),
      { stage: 'dev' },
    );
    assert.equal(plugin.isActive(), false);
  });

  it('activates when AWS_ENDPOINT_URL is set', () => {
    process.env.AWS_ENDPOINT_URL = 'http://127.0.0.1:4566';
    const plugin = new ServerlessSimulithPlugin(
      makeServerless(),
      { stage: 'dev' },
    );
    assert.equal(plugin.isActive(), true);
  });
});