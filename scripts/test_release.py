import datetime as dt
import unittest

from ios_testflight_ci import APP, WIDGET, REPORT, metadata, validate_profile, export_options


class ReleaseTests(unittest.TestCase):
    def test_version(self):
        source = 'version: 0.1.0+1'
        self.assertEqual(metadata(source, 'refs/tags/v0.1.0', '101'), ('0.1.0', '1000.1.1'))
        with self.assertRaises(ValueError):
            metadata(source, 'refs/tags/v0.2.0', '1')
        with self.assertRaises(ValueError):
            metadata(source, 'refs/heads/main', '0')

    def test_internal_only(self):
        for dest, internal in [('export', True), ('upload', True), ('upload', False)]:
            options = export_options('EXAMPLETEA', {}, dest, internal)
            self.assertEqual(options.get('testFlightInternalTestingOnly', False),
                             dest == 'upload' and internal)
            self.assertFalse(options['manageAppVersionAndBuildNumber'])

    def test_profile(self):
        now = dt.datetime.now(dt.timezone.utc)
        team = 'EXAMPLETEA'
        for bundle in [APP, WIDGET, REPORT]:
            ent = {'application-identifier': f'{team}.{bundle}',
                   'com.apple.developer.team-identifier': team}
            profile = dict(TeamIdentifier=[team], ApplicationIdentifierPrefix=[team],
                           UUID='12345678-1234-1234-1234-123456789abc', DeveloperCertificates=[b'cert'],
                           ExpirationDate=now + dt.timedelta(days=1), Entitlements=ent)
            if bundle != WIDGET:
                with self.assertRaises(ValueError):
                    validate_profile(profile, bundle, now)
                ent['com.apple.developer.family-controls'] = True
            if bundle == APP:
                with self.assertRaises(ValueError):
                    validate_profile(profile, bundle, now)
                ent['com.apple.developer.healthkit'] = True
            self.assertEqual(validate_profile(profile, bundle, now)[0], team)
            with self.assertRaises(ValueError):
                validate_profile(profile, bundle, now + dt.timedelta(days=2))
            with self.assertRaises(ValueError):
                validate_profile(dict(profile, ProvisionedDevices=['device']), bundle, now)
