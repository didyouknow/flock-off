/* PRD: OptOutTemplates
Default templates used in prefill; safe to edit.
*/
import Foundation

enum OptOutTemplates {
    static var defaultSubject: String {
        "Request to Opt Out of Data Collection / Retention — [Your Full Name]"
    }

    static var defaultEmailBody: String {
        """
        Date: YYYY-MM-DD

        To: Data Protection Officer
        Organization: [Flock Safety, Inc.]

        Dear Sir or Madam,

        I am requesting that you cease the collection, processing, storage, and retention of any data regarding my vehicle and/or license plate (including images, plate reads, and any derived data) insofar as such data pertains to me, and that you delete any records you hold that identify my vehicle or person.

        Identifying information I provide (if any):
        License plate: [PLATE or N/A]
        Vehicle: [MAKE/MODEL or N/A]
        Email: [your.email@example.com]
        Phone: [(xxx) xxx-xxxx]
        Postal address: [optional]

        Please confirm in writing within 30 days:
        1) Whether you hold any images, plate reads, logs, or other data related to the above identifiers.
        2) A description of the types of data you have retained and the dates thereof.
        3) That you will delete these records and any derived data, and confirmation when that deletion is complete.
        4) The legal basis under which you claim to be retaining my data, and your retention schedules.
        5) Contact information for the person or office handling data deletion requests.

        Data security & access risk:
        Given the sensitivity and scale of ALPR data, there is a non-trivial risk of unauthorized access by criminal actors or foreign adversaries if safeguards fail. Please describe your technical and organizational measures (including encryption at rest/in transit, access controls, third-party sharing, and any cross-border transfers) and how you mitigate risks of unauthorized disclosure.

        Note on preservation of records:
        I am preserving a copy of this request and associated records. If you continue to retain or process this data in violation of applicable law, I (and others) intend to preserve our rights, including seeking appropriate legal remedies.

        Sincerely,
        [Your Full Name]
        Email: [your.email@example.com]
        Phone: [(xxx) xxx-xxxx]
        Address: [optional]
        """
    }
}
