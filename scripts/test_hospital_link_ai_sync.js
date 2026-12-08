const assert = require('assert');
const fs = require('fs');
const path = require('path');

const repoRoot = path.resolve(__dirname, '..');

function read(relativePath) {
  return fs.readFileSync(path.join(repoRoot, relativePath), 'utf8');
}

function testNetUrlDefinesAiDoctorBind() {
  const source = read('lib/api/net_url.dart');
  assert(
    source.includes("aiBindDoctor = '/v1/doctors/bind'"),
    'CommonNetUrl should define AI doctor bind endpoint',
  );
}

function testHospitalLinkKeepsOriginalBindAndSyncsAi() {
  const source = read('lib/ui/hospital_link/hospital_link_logic.dart');
  assert(
    source.includes('CommonNetUrl.bindDoctorV2'),
    'hospital link should keep original in-hospital bindDoctorV2 call',
  );
  assert(
    source.includes('_syncHospitalLinkToAi'),
    'hospital link should sync successful form data to AI backend',
  );
  assert(
    source.includes('await _syncHospitalLinkToAi'),
    'AI sync should be awaited so failures are visible in debug logs',
  );
  assert(
    source.includes('CommonNetUrl.aiBindDoctor'),
    'AI sync should call /v1/doctors/bind',
  );
  assert(
    source.includes('baseKey: HttpManager.baseAIDioKey'),
    'AI sync should use AI dio base URL and token',
  );
  assert(
    source.indexOf('_syncHospitalLinkToAi(') <
      source.indexOf('_saveLinkedPatientInfo('),
    'AI sync should be started before local refresh side effects',
  );
}

function testAiSyncPayloadContainsDepartmentFields() {
  const source = read('lib/ui/hospital_link/hospital_link_logic.dart');
  for (const field of [
    'departmentType',
    'bedNo',
    'inpatientNo',
    'hospital',
    'department',
    'patientName',
    'patientPhone',
    'gender',
    'age',
  ]) {
    assert(
      source.includes(`'${field}'`),
      `AI sync payload should include ${field}`,
    );
  }
  assert(
    !source.includes("'doctorId': formData.department.id"),
    'AI sync should not send in-hospital department id as doctorId',
  );
  assert(
    source.includes('sync hospital link to AI failed'),
    'AI sync failures should be logged for troubleshooting',
  );
  assert(
    source.includes('sync hospital link to AI exception'),
    'AI sync exceptions should be logged and swallowed',
  );
  assert(
    source.includes('start sync hospital link to AI'),
    'AI sync should log before calling network so missing requests can be diagnosed',
  );
  assert(
    source.includes('sync hospital link to AI ok'),
    'AI sync success should be logged for verification',
  );
}

function testHospitalLinkPrefillsAdmissionFieldsFromAiFirst() {
  const source = read('lib/ui/hospital_link/hospital_link_logic.dart');
  const methodMatch = source.match(/Future<void> fillPatientInfoIfNeeded\(\) async \{[\s\S]*?\n  \}/);
  assert(methodMatch, 'should locate fillPatientInfoIfNeeded method');
  const methodSource = methodMatch[0];
  assert(
    methodSource.includes('_fillAdmissionFieldsFromAi'),
    'hospital link form should try AI departmentBinding first',
  );
  assert(
    methodSource.includes('_fillAdmissionFieldsFromLocal'),
    'hospital link form should keep local patient info as fallback',
  );
  assert(
    methodSource.indexOf('_fillAdmissionFieldsFromAi') <
      methodSource.indexOf('_fillAdmissionFieldsFromLocal'),
    'AI departmentBinding should be read before local fallback',
  );
  assert(
    source.includes('CommonNetUrl.aiGetUserInfo'),
    'hospital link form should call AI user endpoint for departmentBinding',
  );
  assert(
    source.includes("content['departmentBinding']"),
    'hospital link form should read departmentBinding from AI user response',
  );
  assert(
    source.includes("binding['bedNo']"),
    'hospital link form should prefill bed number from AI departmentBinding',
  );
  assert(
    source.includes("binding['inpatientNo']"),
    'hospital link form should prefill inpatient number from AI departmentBinding',
  );
}

testNetUrlDefinesAiDoctorBind();
testHospitalLinkKeepsOriginalBindAndSyncsAi();
testAiSyncPayloadContainsDepartmentFields();
testHospitalLinkPrefillsAdmissionFieldsFromAiFirst();

console.log('hospital link AI sync tests passed');
